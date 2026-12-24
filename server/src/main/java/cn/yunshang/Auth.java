package cn.yunshang;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.*;
import jakarta.servlet.http.HttpServletRequest;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;
import java.security.*;
import java.time.Duration;
import java.util.*;

class Problem extends RuntimeException {
    final int code;
    Problem(int code,String message) { super(message); this.code=code; }
    static void check(boolean valid,String message) {
        if(!valid) throw new Problem(400,message);
    }
    static String required(String value,int max,String field) {
        check(value!=null && !value.isBlank() && value.length()<=max,"请检查"+field);
        return value.trim();
    }
}
@RestControllerAdvice
class Errors {
    @ExceptionHandler(Problem.class)
    ResponseEntity<?> problem(Problem e) { return ResponseEntity.status(e.code).body(Map.of("message",e.getMessage())); }
    @ExceptionHandler(DataIntegrityViolationException.class)
    ResponseEntity<?> duplicate() { return problem(new Problem(409,"名称已存在或数据已被引用")); }
}
@RestController
@RequestMapping("/api")
class Auth implements CommandLineRunner {
    private final Accounts accounts;
    private final StringRedisTemplate redis;
    private final HttpServletRequest request;
    @Value("${mall.demo}") boolean demo;
    Auth(Accounts accounts,StringRedisTemplate redis,HttpServletRequest request) {
        this.accounts=accounts; this.redis=redis; this.request=request;
    }
    record Credentials(String username,String password) {}
    record User(int id,String username,boolean admin) {}
    private String hash(String password,String salt) {
        try {
            var key=new PBEKeySpec(password.toCharArray(),HexFormat.of().parseHex(salt),160000,256);
            return HexFormat.of().formatHex(SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(key).getEncoded());
        } catch(GeneralSecurityException e) { throw new IllegalStateException(e); }
    }
    private Account find(String name) {
        return accounts.selectOne(new QueryWrapper<Account>().eq("username",name));
    }
    private Account create(Credentials c,boolean admin) {
        Problem.check(c.username()!=null && c.username().matches("[a-zA-Z0-9_一-龥]{3,24}"),"用户名需为 3–24 位中文、字母、数字或下划线");
        Problem.check(c.password()!=null && c.password().length()>=8 && c.password().length()<=100,"密码长度为 8–100 位");
        Account a=new Account();
        a.username=c.username(); a.admin=admin;
        a.salt=UUID.randomUUID().toString().replace("-","");
        a.digest=hash(c.password(),a.salt);
        accounts.insert(a);
        return a;
    }
    @Override public void run(String... args) {
        if(demo && find("buyer")==null) create(new Credentials("buyer","buyer123"),false);
        if(demo && find("admin")==null) create(new Credentials("admin","admin123"),true);
    }
    private String key() {
        String h=request.getHeader("Authorization");
        if(h==null || !h.startsWith("Bearer ")) throw new Problem(401,"请先登录");
        return "yunshang:session:"+h.substring(7);
    }
    @GetMapping("/me")
    User user() {
        String id=redis.opsForValue().get(key());
        Account a=id==null ? null : accounts.selectById(Integer.valueOf(id));
        if(a==null) throw new Problem(401,"登录已过期，请重新登录");
        return new User(a.id,a.username,a.admin);
    }
    void admin() { if(!user().admin()) throw new Problem(403,"需要商家权限"); }
    private Object session(Account a) {
        String token=UUID.randomUUID().toString();
        redis.opsForValue().set("yunshang:session:"+token,a.id.toString(),Duration.ofDays(7));
        return Map.of("token",token,"user",new User(a.id,a.username,a.admin));
    }
    @PostMapping("/register") Object register(@RequestBody Credentials c) { return session(create(c,false)); }
    @PostMapping("/login") Object login(@RequestBody Credentials c) {
        Account a=find(Problem.required(c.username(),32,"用户名"));
        if(a==null || c.password()==null || c.password().length()>100 ||
            !MessageDigest.isEqual(a.digest.getBytes(),hash(c.password(),a.salt).getBytes()))
            throw new Problem(401,"用户名或密码错误");
        return session(a);
    }
    @PostMapping("/logout") void logout() { redis.delete(key()); }
}
