// Use local SVG outlines and short labels. Never insert player/room data as HTML.
const glyphs={
 map:'M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3ZM9 3v15M15 6v15',
 actors:'M9 3a4 4 0 1 0 .01 0M2 20v-2a6 5 0 0 1 6-5h3a6 5 0 0 1 6 5v2M17 4a4 4 0 0 1 0 7M19 14q3 1 3 5',
 quality:'M3 4h18v12H3z M9 20h6 M12 16v4 M6 13l4-4 3 2 5-4',
 play:'M7 4v16l13-8Z',
 more:'M4 6h6m4 0h6M4 12h12m4 0h1M4 18h3m4 0h9 M10 4h4v4h-4zM15 10h4v4h-4zM7 16h4v4H7z',
 mode:'M4 16l8-4 8 4-8 4zM3 10l9-5 9 5-9 5z',
 life:'M3 5h7l2 2 2-2h7v14h-7l-2 2-2-2H3zM12 7v13',
 hour:'M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M5 19l1.5-1.5m11-11L19 5M7 12a5 5 0 1 0 10 0 5 5 0 0 0-10 0',
 view:'M2 12q10-16 20 0-10 16-20 0ZM9 12a3 3 0 1 0 6 0 3 3 0 0 0-6 0',
 restore:'M3 5v6h6M4 10a8.5 8.5 0 1 1 3 9M12 8v5l3 1',
 share:'M10 14l4-4M9 7l2-2a5 5 0 0 1 7 7l-2 2M15 17l-2 2a5 5 0 1 1-7-7l2-2',
 exit:'M10 4H4v16h6m-1-8h12m-5-5 5 5-5 5',
 walk:'M13 3.5a1.6 1.6 0 1 0 3.2 0 1.6 1.6 0 0 0-3.2 0M5 11l4-3 4-1 3 5h4M13 8l-3 6 4 2 2 5M10 14l-2 4-4 3',
 car:'M3 17v-6l2-1 2-5h10l2 5 2 1v6H3ZM6 10h12M6 13h2m8 0h2M5 17v3h2v-3m10 0v3h2v-3',
 dozer:'M5 15V8h8l2 7M4 8l2-4h6l1 4M5 15h8a3 3 0 0 1 0 6H5a3 3 0 0 1 0-6ZM15 13l5 3m0-5v9h2M6 18h6',
 glide:'M2 9l9-3v12l-3-6-6-1zm20 0-9-3v12l3-6 6-1z',
 plane:'M12 2l2 7 8 5v2l-8-2v4l2 3H8l2-3v-4l-8 2v-2l8-5z',
 wep0:'M4 18l-2 4 5-2m2-3-5-5 4-1C11 5 15 3 21 3c0 6-2 10-8 13l-1 4-3-3ZM15 9h.1',
 wep1:'M3 8h14l4 4-4 4H3m3-4h7M2 5h8m-8 14h8',
 wep2:'M8 12a4 4 0 1 0 8 0 4 4 0 0 0-8 0M2 12a10 5 0 1 0 20 0 10 5 0 1 0-20 0M12 2v2m0 16v2',
 tour:'M2 20l6-15 4 9 3-5 7 11ZM9 4h6v4h-4',
 check:'M4 12l5 5L20 6'
};
const icon=k=>glyphs[k]?'<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.95" stroke-linecap="round" stroke-linejoin="round"><path d="'+glyphs[k]+'"/></svg>':'';
const action=(cmd,text,ico=cmd,cls='',hint='')=>'<button type="button" data-cmd="'+cmd+'" class="'+cls+'">'+icon(ico)+'<span>'+text+(hint?'<small>'+hint+'</small>':'')+'</span></button>';
const grid=(items,c='')=>'<div class="action-grid '+c+'">'+items.join('')+'</div>';
export function pauseMenu(hud,drawer,level,shades,title,full,online){
 const [,m,sandbox,,time]=hud;
 const life=drawer==='social',settings=drawer==='options';
 if(settings||life){
  const list=life?[action('life','生活手册'),action('chat','打招呼'),action('read','阅读'),...(hud[40]?[action('eat','用餐')]:[]),action('tour','校园导览')]:[
   action('quality','画质 · '+shades[level]),action('hour',online?(window.xit?.stats?.at(-1)?.host?'切换全房天气':'跟随房主天气'):'晴雨时段'),action('view','切换视角'),
   action('music',hud[29]?'打开声音':'静音'),action('damp',hud[32]?'恢复震动':'减弱震动'),
   ...(m===4?[action('gear',hud[19]?'收起机轮':'放下机轮'),action('flap','襟翼 '+hud[33]+' 档'),action('runway','校外跑道')]:m===0?[action('first','人眼视角')]:[action('recover','脱困')]),
   ...(full?[action('full','切换全屏')]:[]),...(m===1?[action('headlight','切换车灯')]:[]),action('tour','校园导览')
  ];
  return title(life?'校园生活':'更多操作',grid(list,'compact')+action('close','返回菜单','','return-bar'),'settings-sheet')
 }
 const primary=[action('map','校园地图'),action('actors','更换奶蛙'),action('quality','画质 · '+shades[level]),action('hour',online?(window.xit?.stats?.at(-1)?.host?'切换全房天气':'跟随房主天气'):'晴雨时段'),action('view','切换视角'),action('options','更多操作','more')];
 const group=[sandbox?action('restore',online?'全房复原':'复原场景','restore','warn'):action('social','校园生活','life'),
   online?action('share','邀请好友'):action('mode',sandbox?'日常漫游':'破坏沙盒'),
   action('leave',online?'退出房间':'单人主页','exit','leave-btn')];
 const caption=(online?'联机中 · 其他玩家仍在游戏':sandbox?'破坏沙盒':'日常漫游')+'　/　'+['晴日','夕照','多云','夜游','阵雨','夜雨'][time%6];
 return title(online?'联机菜单':'已暂停','<div class="play-caption">'+caption+'</div>'+action('resume','继续游戏','play','resume-game')+grid(primary)+grid(group,'bottom-actions'),'pause-sheet')
}
export function choiceSheet(items,ids,tips,selected){
 return '<div class="choice-grid">'+items.map((word,i)=>'<button type="button" data-cmd="'+ids[i]+'" aria-pressed="'+(selected===i)+'" class="'+(selected===i?'is-selected':'')+'">'+icon(ids[i])+'<span>'+word+'<small>'+tips[i]+'</small></span>'+(selected===i?'<i>'+icon('check')+'</i>':'')+'</button>').join('')+'</div>'
}
