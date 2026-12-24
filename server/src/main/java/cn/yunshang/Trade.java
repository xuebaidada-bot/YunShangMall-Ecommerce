package cn.yunshang;

import org.springframework.jdbc.core.*;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import java.util.*;
import java.time.*;
import java.time.format.DateTimeFormatter;
import static cn.yunshang.Problem.*;

@RestController
@RequestMapping("/api")
class Trade {
    private final JdbcTemplate db;
    private final Auth auth;
    private final Products products;
    Trade(JdbcTemplate db, Auth auth, Products products) {
        this.db=db; this.auth=auth; this.products=products;
    }
    record Line(int productId,int qty,int price) {}
    record Checkout(String requestId,String recipient,String phone,String address,boolean fromCart,List<Line> items) {}
    record Shipping(String tracking,String reason) {}
    // Serialize cart and checkout writes for one buyer, including retries from other clients.
    private int lockBuyer() {
        int uid=auth.user().id();
        return db.queryForObject("select id from account where id=? for update",Integer.class,uid);
    }
    private List<Map<String,Object>> cart(int uid) {
        return db.queryForList("select p.*,c.qty from cart c join product p on c.product_id=p.id where c.user_id=? order by p.id",uid);
    }
    @GetMapping("/cart") Object cart() { return cart(auth.user().id()); }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    @PutMapping("/cart/{id}") public Object updateCart(@PathVariable int id,@RequestBody Map<String,Integer> body) {
        int uid=lockBuyer();
        Integer qty=body.get("qty");
        check(qty!=null && qty>=0 && qty<=99,"数量需在 0–99 之间");
        if(qty==0) db.update("delete from cart where user_id=? and product_id=?",uid,id);
        else {
            Product p=products.selectById(id);
            check(p!=null && p.active && p.stock>=qty,"商品已下架或库存不足");
            db.update("insert into cart values(?,?,?) on duplicate key update qty=?",uid,id,qty,qty);
        }
        return cart(uid);
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    @PostMapping("/orders") public Object create(@RequestBody Checkout c) {
        int uid=lockBuyer();
        String key=required(c.requestId,64,"请求编号");
        var prior=db.queryForList("select id,total from orders where user_id=? and request_id=?",uid,key);
        if(!prior.isEmpty()) return prior.get(0);
        String recipient=required(c.recipient,24,"收件人");
        String address=required(c.address,160,"地址");
        check(c.phone!=null && c.phone.matches("1[0-9]{10}"),"请填写正确的手机号");
        check(c.items!=null && !c.items.isEmpty() && c.items.size()<=100,"请选择 1–100 种商品");
        var lines=new TreeMap<Integer,Line>();
        for(Line line:c.items) {
            check(line!=null && line.qty>=1 && line.qty<=99 && lines.put(line.productId,line)==null,"商品重复或数量无效");
        }
        long total=0;
        // Take product locks in ID order. Snapshot the exact rows being charged.
        var goods=new ArrayList<Product>();
        for(Line line:lines.values()) {
            if(c.fromCart) check(db.update("delete from cart where user_id=? and product_id=? and qty=?",uid,line.productId,line.qty)==1,"购物车有变动，请重新结算");
            Product p=products.selectOne(new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<Product>()
                    .eq("id",line.productId).last("FOR UPDATE"));
            check(p!=null && p.active,"商品已下架");
            check(p.price==line.price,"商品价格已变动，请刷新后重试");
            check(p.stock>=line.qty,p.name+"库存不足");
            db.update("update product set stock=stock-?,version=version+1 where id=?",line.qty,p.id);
            goods.add(p);
            total+=(long)p.price*line.qty;
        }
        String id=LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyMMddHHmmss"))+
                UUID.randomUUID().toString().substring(0,8).toUpperCase(Locale.ROOT);
        db.update("insert into orders(id,user_id,request_id,status,total,recipient,phone,address) values(?,?,?,'PENDING',?,?,?,?)",
                id,uid,key,total,recipient,c.phone,address);
        for(Product p:goods) db.update("insert into order_item values(?,?,?,?,?,?,?)",id,p.id,p.name,p.spec,p.image,p.price,lines.get(p.id).qty);
        return Map.of("id",id,"total",total);
    }
    @GetMapping("/orders") Object orders(@RequestParam(defaultValue="false") boolean all,
            @RequestParam(defaultValue="") String status,@RequestParam(defaultValue="") String q,
            @RequestParam(defaultValue="1") int page) {
        check(page>0 && page<=100000,"无效页码");
        String where=" from orders where 1=1";
        var params=new ArrayList<Object>();
        if(all) auth.admin();
        else { where+=" and user_id=?"; params.add(auth.user().id()); }
        if(!status.isBlank()) { where+=" and status=?"; params.add(status); }
        if(!q.isBlank()) {
            where+=" and (id like ? or recipient like ? or phone like ?)";
            for(int i=0;i<3;i++) params.add("%"+q.trim()+"%");
        }
        Long total=db.queryForObject("select count(*)"+where,Long.class,params.toArray());
        var rows=db.queryForList("select (select reason from refund where order_id=orders.id) as reason,(select reply from refund where order_id=orders.id) as reply,id,status,total,recipient,phone,address,tracking,date_format(created_at,'%Y-%m-%d %H:%i') as createdAt"
                +where+" order by created_at desc,id desc limit 10 offset "+((page-1)*10),params.toArray());
        if(!rows.isEmpty()) {
            var ids=rows.stream().map(r->r.get("id")).toArray();
            var details=db.queryForList("select order_id as orderId,product_id as productId,name,spec,image,price,qty from order_item where order_id in ("
                    +String.join(",",Collections.nCopies(ids.length,"?"))+") order by product_id",ids);
            for(var row:rows) row.put("items",details.stream().filter(d->d.get("orderId").equals(row.get("id"))).toList());
        }
        return Map.of("total",total,"items",rows);
    }
    @Transactional
    @PostMapping("/orders/{id}/{action}") public void change(@PathVariable String id,@PathVariable String action,
                                                             @RequestBody(required=false) Shipping body) {
        if(action.equals("ship")) {
            auth.admin();
            String tracking=required(body==null?null:body.tracking,80,"物流公司和单号");
            check(db.update("update orders set status='SHIPPED',tracking=? where id=? and status='PAID'",tracking,id)==1,"仅待发货订单可发货");
            return;
        }
        if(action.equals("approve") || action.equals("reject")) {
            auth.admin();
            boolean approved=action.equals("approve");
            String reply=approved?"已同意全额退款":required(body==null?null:body.reason,120,"拒绝原因");
            check(db.update("update orders set status=? where id=? and status='REFUNDING'",approved?"REFUNDED":"PAID",id)==1,"申请已处理或不存在");
            db.update("update refund set reply=? where order_id=?",reply,id);
            if(approved) restore(id);
            return;
        }
        int uid=auth.user().id();
        if(action.equals("refund")) {
            String reason=required(body==null?null:body.reason,120,"退款原因");
            check(db.update("update orders set status='REFUNDING' where id=? and user_id=? and status='PAID'",id,uid)==1,"只能申请未发货订单退款");
            db.update("insert into refund(order_id,reason) values(?,?) on duplicate key update reason=?,reply=''",id,reason,reason);
            return;
        }
        String target=switch(action) {
            case "pay" -> "PAID"; // Local simulated payment only
            case "cancel" -> "CANCELLED";
            case "receive" -> "DONE";
            default -> throw new Problem(400,"操作无效");
        };
        String source=action.equals("receive")?"SHIPPED":"PENDING";
        check(db.update("update orders set status=? where id=? and user_id=? and status=?",target,id,uid,source)==1,"订单不存在或状态已变动");
        if(action.equals("cancel")) restore(id);
    }
    private void restore(String id) {
            var items=db.queryForList("select product_id,qty from order_item where order_id=? order by product_id",id);
            for(var item:items) db.update("update product set stock=stock+?,version=version+1 where id=?",item.get("qty"),item.get("product_id"));
    }
}
