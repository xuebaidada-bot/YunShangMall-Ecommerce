package cn.yunshang;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;
import java.util.*;
import static cn.yunshang.Problem.*;

@RestController
@RequestMapping("/api")
class Center {
    private final Auth auth;
    private final JdbcTemplate db;
    Center(Auth auth, JdbcTemplate db) { this.auth=auth; this.db=db; }

    private int owner(String kind) {
        check(kind.equals("favorites") || kind.equals("history"),"无效清单");
        return auth.user().id();
    }
    @GetMapping("/saved/{kind}")
    Object list(@PathVariable String kind) {
        return db.queryForList("select p.* from saved_product s join product p on s.product_id=p.id "+
            "where s.user_id=? and s.kind=? order by s.touched desc,p.id desc",owner(kind),kind);
    }
    @PutMapping("/saved/{kind}/{id}")
    Object save(@PathVariable String kind,@PathVariable int id) {
        int uid=owner(kind);
        check(db.queryForObject("select count(*) from product where id=? and active=1",Integer.class,id)==1,"商品不可用");
        db.update("insert into saved_product(user_id,kind,product_id) values(?,?,?) on duplicate key update touched=now(6)",uid,kind,id);
        return Map.of("favorite",db.queryForObject("select count(*) from saved_product where user_id=? and kind='favorites' and product_id=?",Integer.class,uid,id)>0);
    }
    @DeleteMapping("/saved/{kind}/{id}")
    void remove(@PathVariable String kind,@PathVariable int id) {
        db.update("delete from saved_product where user_id=? and kind=? and product_id=?",owner(kind),kind,id);
    }
    @DeleteMapping("/saved/history")
    void clear() {
        db.update("delete from saved_product where user_id=? and kind='history'",auth.user().id());
    }
    @GetMapping("/admin/summary")
    Object summary() {
        auth.admin();
        var data=db.queryForMap("select count(*) as orderCount, count(case when status='PAID' then 1 end) as waiting,"+
            "count(case when status='REFUNDING' then 1 end) as reviewing,"+
            "coalesce(sum(case when status in ('PAID','SHIPPED','DONE') then total else 0 end),0) as sales from orders");
        data.put("low",db.queryForObject("select count(*) from product where active=1 and stock<=10",Long.class));
        data.put("top",db.queryForList("select i.product_id as id,max(i.name) as name,sum(i.qty) as units,sum(i.qty*i.price) as amount "+
            "from order_item i join orders o on o.id=i.order_id where o.status in ('PAID','SHIPPED','DONE') "+
            "group by i.product_id order by units desc,id limit 8"));
        return data;
    }
}
