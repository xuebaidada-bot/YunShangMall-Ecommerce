package cn.yunshang;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import org.springframework.web.bind.annotation.*;
import java.util.*;
import static cn.yunshang.Problem.*;

@RestController
@RequestMapping("/api")
class Catalog {
    private final Auth auth;
    private final Products products;
    private final Categories categories;
    Catalog(Auth auth, Products products, Categories categories) {
        this.auth=auth; this.products=products; this.categories=categories;
    }
    @GetMapping("/categories") List<Category> list() {
        return categories.selectList(new QueryWrapper<Category>().orderByAsc("id"));
    }
    @PostMapping("/admin/categories") Category saveCategory(@RequestBody Category c) {
        auth.admin();
        c.name=required(c.name,12,"分类名（最多 12 字）");
        if(c.id==null) categories.insert(c);
        else check(categories.updateById(c)==1,"分类不存在");
        return c;
    }
    @DeleteMapping("/admin/categories/{id}") void delete(@PathVariable int id) {
        auth.admin();
        check(products.selectCount(new QueryWrapper<Product>().eq("category_id",id))==0,"请先移走该分类下的商品");
        categories.deleteById(id);
    }
    @GetMapping("/products") Object page(@RequestParam(defaultValue="1") int page,
          @RequestParam(defaultValue="10") int size,@RequestParam(defaultValue="0") int category,
          @RequestParam(defaultValue="") String q,@RequestParam(defaultValue="") String sort,
          @RequestParam(defaultValue="false") boolean all, @RequestParam(required=false) Integer low) {
        check(page>=1 && page<=100000 && size>=1 && size<=60,"无效分页");
        if(all || low!=null) auth.admin();
        var query=new QueryWrapper<Product>().eq(!all || low!=null,"active",true).le(low!=null,"stock",low)
            .eq(category>0,"category_id",category).like(!q.isBlank(),"name",q.trim());
        long count=products.selectCount(query);
        if(sort.equals("asc") || sort.equals("desc")) query.orderBy(true,sort.equals("asc"),"price");
        if(low!=null) query.orderByAsc("stock");
        query.orderBy(true,!all,"id").last("LIMIT "+size+" OFFSET "+((page-1)*size));
        return Map.of("items",products.selectList(query),"total",count);
    }
    @GetMapping("/products/{id}") Product product(@PathVariable int id) {
        Product p=products.selectById(id);
        check(p!=null && p.active,"商品已下架");
        return p;
    }
    @PostMapping("/admin/products") Product save(@RequestBody Product p) {
        auth.admin();
        p.name=required(p.name,64,"商品名称");
        p.spec=required(p.spec,64,"规格");
        p.image=required(p.image,512,"图片地址");
        check(p.image.startsWith("https://") || p.image.matches("/images/[a-zA-Z0-9._-]+"),"请输入 HTTPS 图片地址或本地商品图片路径");
        check(p.categoryId!=null && categories.selectById(p.categoryId)!=null,"分类不存在");
        check(p.price!=null && p.price>0 && p.price<=100000000 && p.stock!=null && p.stock>=0 && p.stock<=10000000 && p.active!=null,"价格、库存或状态无效");
        p.tag=Objects.toString(p.tag,"").trim();
        p.description=Objects.toString(p.description,"").trim();
        check(p.tag.length()<=16 && p.description.length()<=500,"标签或描述过长");
        if(p.id==null) { p.version=0; products.insert(p); }
        else {
            check(p.version!=null,"请刷新后重试");
            int old=p.version++;
            check(products.update(p,new UpdateWrapper<Product>().eq("id",p.id).eq("version",old))==1,"商品或库存已变动，请刷新后重试");
        }
        return p;
    }
}
