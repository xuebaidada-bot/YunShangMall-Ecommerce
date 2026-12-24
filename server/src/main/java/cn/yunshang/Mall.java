package cn.yunshang;

import org.springframework.boot.*;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.web.servlet.config.annotation.*;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.stereotype.Controller;
import com.baomidou.mybatisplus.annotation.*;
import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import org.apache.ibatis.annotations.Mapper;

@SpringBootApplication
@Controller
public class Mall implements WebMvcConfigurer {
    public static void main(String[] args) { SpringApplication.run(Mall.class,args); }
    @Override public void addResourceHandlers(ResourceHandlerRegistry registry) {
        registry.addResourceHandler("/admin/**").addResourceLocations("file:../admin/dist/");
    }
    @GetMapping({"/admin","/admin/"})
    public String admin() { return "redirect:/admin/index.html"; }
}
class Account {
    @TableId(type=IdType.AUTO) public Integer id;
    public String username,salt,digest;
    public Boolean admin;
}
class Category {
    @TableId(type=IdType.AUTO) public Integer id;
    public String name;
}
class Product {
    @TableId(type=IdType.AUTO) public Integer id;
    public Integer categoryId,price,stock,version;
    public String name,spec,description,image,tag;
    public Boolean active;
}
@Mapper interface Products extends BaseMapper<Product> {}
@Mapper interface Categories extends BaseMapper<Category> {}
@Mapper interface Accounts extends BaseMapper<Account> {}
