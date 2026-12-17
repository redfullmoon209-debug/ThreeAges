const {chromium}=require('playwright');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--no-sandbox','--enable-webgl','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']});
 const page=await browser.newPage({viewport:{width:960,height:540}});
 let fatal=null;
 page.on('console',m=>{if(['warning','error'].includes(m.type())) console.log('BROWSER',m.type(),m.text().slice(0,500)); if(/SCRIPT ERROR|Failed to load script|Missing scene in pack|Map pack download\/mount failed/.test(m.text())) fatal=m.text();});
 page.on('pageerror',e=>console.log('PAGE_ERROR',String(e)));
 page.on('requestfailed',r=>console.log('REQUEST_FAILED',r.url(),r.failure()?.errorText));
 try {
   await page.goto(process.env.THREEAGES_TEST_URL || 'http://127.0.0.1:8765/',{waitUntil:'domcontentloaded',timeout:60000});
   await page.waitForURL(url => /\/v[0-9a-f]{12}\/$/.test(url.pathname), {timeout:60000,waitUntil:'domcontentloaded'});
   const deadline=Date.now()+300000;
   while(Date.now()<deadline){if(fatal) throw new Error(fatal); const state=await page.evaluate(()=>window.threeAgesState).catch(()=>null); if(state==='playable') break; if(['map_failed','map_missing'].includes(state)) throw new Error('Map startup failed'); await new Promise(r=>setTimeout(r,1000));}
   if(!(await page.evaluate(()=>window.threeAgesState==='playable'))) throw new Error('Playable state not reached');
   await page.waitForTimeout(3000);
   if(fatal) throw new Error(fatal);
   if(!(await page.evaluate(()=>window.threeAgesState==='playable' && getComputedStyle(document.getElementById('threeages-boot')).display==='none'))) throw new Error('Game overlay remains visible');
   if(process.env.THREEAGES_EXPECT_VERSION && !page.url().includes('/v'+process.env.THREEAGES_EXPECT_VERSION.slice(0,12)+'/')) throw new Error('Unexpected published version: '+page.url());
   const info=await page.evaluate(()=>({clean:window.threeAgesCleanCity,buildings:window.threeAgesBuildingCount,pos:window.threeAgesPosition}));
   if(!info.clean || info.buildings<8 || !info.pos || Math.hypot(info.pos[0],info.pos[2])<7) throw new Error('Clean city acceptance failed: '+JSON.stringify(info));
   const shot=await page.screenshot({path:'browser-smoke.png'});
   const pink=await page.evaluate(async (data)=>{
      const im=new Image(); im.src=data; await im.decode();
      const c=document.createElement('canvas');c.width=im.width;c.height=im.height;
      const ctx=c.getContext('2d');ctx.drawImage(im,0,0);
      const pixels=ctx.getImageData(0,0,c.width,c.height).data;
      let count=0;for(let i=0;i<pixels.length;i+=4){if(pixels[i]>=245 && pixels[i+1]<=12 && pixels[i+2]>=245)count++;}
      return count;
   },'data:image/png;base64,'+shot.toString('base64'));
   console.log('CITY_VISUAL_CHECK exact_magenta_pixels',pink,'buildings',info.buildings);
   if(pink>20) throw new Error('Visible magenta material in startup view: '+pink+' pixels');
   await page.locator('canvas').first().focus();
   // Verify actual player movement, not merely that the engine started.
   await page.keyboard.down('KeyD');
   await page.waitForTimeout(1400);
   await page.keyboard.up('KeyD');
   await page.waitForTimeout(700);
   const moved=await page.evaluate(()=>window.threeAgesPosition);
   if(!moved || Math.hypot(moved[0]-info.pos[0],moved[2]-info.pos[2])<0.25) throw new Error('Player movement failed');
   await page.screenshot({path:'browser-smoke-side.png'});
   if(fatal) throw new Error(fatal);
   console.log('BROWSER_PLAYABLE',page.url(),'CLEAN_CITY_BUILDINGS',info.buildings);
 } catch(e){
   console.log('STARTUP_STATE',await page.evaluate(()=>({state:window.threeAgesState,message:document.querySelector('#threeages-message')?.textContent,detail:document.querySelector('#threeages-detail')?.textContent})).catch(()=>null));
   await page.screenshot({path:'browser-smoke.png'}).catch(()=>{});
   throw e;
 } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exit(1)});
