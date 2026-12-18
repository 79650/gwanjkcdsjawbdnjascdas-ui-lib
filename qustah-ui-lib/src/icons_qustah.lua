-- The lib's own icon sheet (repo folder qustah/icons, drawn by tools/gen_filled_sheet.py): filled icons
-- (Solar Bold, a few Material Design Icons) at 14, 16, 20, 24, 28, 30 px, pixel for pixel with no grey edges.
-- Downloaded once and used before the lucide sheets (icons.lua); icons are snapped to these sizes.
return {
    Id = "qustah", Version = 42,
    Files = { "qustah-v42-1.png" },
    SmoothFiles = { "qustah-v42-s1.png" }, -- (the same cells, smooth edges)
    Names = "account,activity,alien,app-window,arrow-down-to-line,arrow-left-right,arrow-right,axe,backpack,ban,bed,bell,bell-off,bell-ring,blend,book,bookmark,box,box-expand,boxes,brick-wall,bug,calendar,camera,cards-playing,cart,chart-bar,chart-column,check,check-check,chevron-down,chevron-right,chevron-up,circle,circle-alert,circle-check,circle-dashed,circle-dot,circle-stop,circle-x,clipboard-copy,clock,clock-4,code,coins,copy,crosshair,crown,diameter,dices,dna,dock,dot,download,droplet,droplets,dumbbell,earth,ellipsis,eye,eye-off,eye-solid,fan,fast-forward,fist,flame,folder-open,footprints,frog,gamepad-2,gauge,ghost,gift,globe-earth,graduation-cap,hammer-wrench,hand,hand-fist,hash,hat-glasses,heading,heart,heart-pulse,history,home-2,hourglass,house,id-card,image,import,inbox,info,key,key-round,keyboard,layers,layout-dashboard,layout-grid,lightbulb,link,list,list-checks,loader,loader-circle,lock,log-in,log-out,map,map-pin,maximize-2,menu,message-circle,minimize-2,minus,monitor,mouse,mouse-pointer,move,navigation,newspaper,paint-bucket,paintbrush,palette,pen-line,pencil,percent,person-standing,pin,pistol,plus,power,rabbit,radar,rainbow,record,refresh-cw,repeat,robot,rotate-ccw,ruler,sack,save,scan,scan-eye,scan-search,scope,scroll,scroll-text,search,send,server,server-off,settings,settings-2,share-2,shield,shield-alert,shield-check,shield-half,shirt,shuffle,skull,sliders-horizontal,sliders-tune,sliders-vertical,smile,soup,sparkle,sparkles,spline,square,square-check-fill,square-info-fill,square-terminal,star,star-off,sticky-note,store,sun,sun-moon,switch-camera,sword,swords,table,tag,target,target-in-sight,terminal,text-align-start,timer,toggle-right,toolbox,trash-2,trending-down,trending-up,triangle-alert,trophy,tv-classic,type,undo-2,upload,user,user-multiple,user-round,user-round-cog,user-rounded,users,venetian-mask,video,volume,volume-2,waypoints,wifi,wind,wrench,x,yin-yang,zap",
    Sizes = {
        [14] = { 1, 0, 64 },
        [16] = { 1, 64, 56 },
        [20] = { 1, 136, 46 },
        [24] = { 1, 246, 39 },
        [28] = { 1, 402, 34 },
        [30] = { 1, 612, 32 },
    },
}
