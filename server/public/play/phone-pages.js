const newStops=[["row_seats","三排红椅","太极广场"],["rc_pattern","太极石纹","太极广场"],["rc_steps","看台过道","太极广场"],["rc_field","广场中心","太极广场"],["rc_museum","博物馆正面","日新和博物馆"],["rc_door","南阶入口","日新和博物馆"],["rc_rx","穿堂院口","日新和博物馆"],["rc_rxin","日新内院","日新和博物馆"],["rc_east","东侧外梯","日新和博物馆"],["rc_mdwest","明德西南角","明德和书院"],["rc_md","明德南门","明德和书院"],["rc_mdcourt","内庭连廊","明德和书院"],["rc_west","友敏苑","明德和书院"],["rc_opp","友仁与友爱","明德和书院"],["rc_music","音乐港入口","音乐港和展览馆"],["rc_concert","音乐厅前庭","音乐港和展览馆"],["rc_student","交流中心","音乐港和展览馆"],["rc_bridge","架空连廊","音乐港和展览馆"],["rc_expo","展览馆西翼","音乐港和展览馆"],["rc_stone","园石题刻","天鹭园和步道"],["rc_pool","亲水台阶","天鹭园和步道"],["rc_platform","木平台","天鹭园和步道"],["rc_tong","同舟园","天鹭园和步道"],["rc_bai","百树园牌坊","天鹭园和步道"],["rc_work","工程坊南径","天鹭园和步道"]];
import {avatars,places} from './phone-data.js';
const arrow='<svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M20 12H4m6 6-6-6 6-6"/></svg>';
const top=(title,tag)=>'<header><button id="touch-back" data-cmd="back">'+arrow+'返回</button><strong>'+title+'</strong><small>'+tag+'</small></header>';
export function cardPage(name,h){
 if(name==='actors')return '<section class="selection" id="roster">'+top('更换奶蛙','已选 '+avatars[h[14]][1])+'<div class="avatar-grid touch-scroll">'+avatars.map(([k,l],i)=>'<button data-cmd="actor/'+i+'" class="'+(i===h[14]?'chosen':'')+'" aria-pressed="'+(i===h[14])+'"><img decoding="async" src="/play/touch/'+k+'.png" alt=""><span>'+l+'</span></button>').join('')+'</div></section>';
 const x=(h[20]+679.5)/15,y=(h[21]+555.5)/10;
 const pin=(x,y,c)=>'<i class="'+c+'" style="left:'+x+'%;top:'+y+'%"></i>';
 const me=(x>0&&x<100&&y>0&&y<100)?pin(x,y,'map-me'):'';
 const points=places.map(([k,a,x,y],i)=>pin(x,y,'map-mark')).join('');
 const scenic=newStops.map(([id,title,area],i)=>
  (i===0||newStops[i-1][2]!==area?'<div class="area-title">'+area+'</div>':'')+
  '<button data-cmd="site/'+id+'"><small>◇</small><b>'+title+'</b><span>›</span></button>').join('');
 const list=places.map(([label,area],i)=>'<button data-cmd="go/'+i+'"><small>'+('0'+(i+1)).slice(-2)+'</small><b>'+label+'</b><span>›</span></button>').join('');
 return '<section class="selection" id="destinations">'+top('校园地图','校园新景 '+newStops.length+' 处')+'<div class="map-split"><div class="map-picture"><div class="map-inset"><img src="/play/touch/map.png" alt="厦门工学院校园平面图">'+points+me+'</div><div class="map-here"><i></i>'+ (me?'当前位置':'当前在校外')+'<b>点地名即可前往</b></div></div><div class="destination-list touch-scroll">'+scenic+'<div class="area-title">常用地点</div>'+list+'</div></div></section>';
}
