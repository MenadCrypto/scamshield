// ScamShield AI — محرك التقييم v1 (المرحلة 3): قواعد صريحة قابلة للتفسير، بلا نتائج وهمية.
// لا يُخزَّن نص الرسالة إطلاقاً؛ تُسجَّل النتيجة وأسبابها فقط.
window.SS_ENGINE=(function(){
"use strict";
if(!String.prototype.endsWith){String.prototype.endsWith=function(s){return this.length>=s.length&&this.slice(this.length-s.length)===s;};}
var OFFICIAL=["poste.dz","baridimob.poste.dz","naqel.poste.dz","bea.dz","bna.dz","cpa-bank.dz","badr-bank.dz","bdl.dz"];
var SUB_TOKENS=["poste","baridi","ccp"];
var EQ_TOKENS=["bna","bea","cpa","badr"];
var SHORT=["bit.ly","tinyurl.com","cutt.ly","t.co","is.gd","rebrand.ly","bit.do","rb.gy","shorturl.at","ow.ly","tiny.cc","shorte.st","bl.ink","clck.ru","ouo.io","adf.ly","s.id"];
var TLDS=["tk","ml","ga","cf","gq","xyz","top","click","work","rest","buzz","icu","zip","mov","sbs"];
var HOSTS=["github.io","gitlab.io","vercel.app","netlify.app","pages.dev","firebaseapp.com","web.app","herokuapp.com","000webhostapp.com","glitch.me","repl.co","onrender.com","bitbucket.io","w3spaces.com"];

function hostOf(u){u=String(u).trim();if(!/^https?:\/\//i.test(u))u="http://"+u;try{return new URL(u).hostname.toLowerCase();}catch(e){return null;}}
function pathOf(u){u=String(u).trim();if(!/^https?:\/\//i.test(u))u="http://"+u;try{return new URL(u).pathname.toLowerCase();}catch(e){return "";}}
function isOfficial(h){return OFFICIAL.some(function(d){return h===d||h.endsWith("."+d);});}

function analyzeLink(raw){
 var res={score:0,reasons:[],verdict:"غير مؤكد",host:null};
 var h=hostOf(raw);
 if(!h){res.reasons.push({t:"النص ليس رابطاً صالحاً",w:0});return res;}
 res.host=h;
 function add(w,t){res.score+=w;res.reasons.push({t:t,w:w});}
 var path=pathOf(raw);
 if(/^\d{1,3}(\.\d{1,3}){3}$/.test(h)) add(55,"الرابط يستعمل عنوان IP بدل اسم نطاق — أسلوب شائع في صفحات التصيّد");
 h.split(".").forEach(function(l){if(l.indexOf("xn--")===0)add(50,"نطاق مشفّر (Punycode) قد يحاكي نطاقاً معروفاً بأحرف متشابهة");});
 if(/[а-яёα-ωί]/i.test(h)) add(55,"النطاق يحتوي أحرفاً غير لاتينية تشبه الأحرف العادية (خدعة Homoglyph)");
 var at=raw.indexOf("@"),hp=raw.indexOf(h);
 if(at>-1&&hp>-1&&at<hp) add(45,"الرابط يستعمل رمز @ لإخفاء العنوان الحقيقي");
 var official=isOfficial(h);
 if(official){res.score=Math.min(res.score,5);res.verdict="آمن";res.reasons.unshift({t:"نطاق رسمي معروف (قائمة يدوية: بريد الجزائر والبنوك الكبرى)",w:0});return res;}
 var parts=h.split(/[.\-_]/);var brandHit=SUB_TOKENS.some(function(b){return parts.some(function(p){return p.indexOf(b)>=0;});})||EQ_TOKENS.some(function(b){return parts.indexOf(b)>=0;});
 if(brandHit) add(80,"النطاق يحتوي اسم جهة رسمية (بريد الجزائر/CCP/البنوك) وهو ليس نطاقها الرسمي — انتحال هوية");
 if(SHORT.indexOf(h)>=0) add(35,"رابط مختصر يخفي وجهته الحقيقية");
 var ext=h.split(".").pop();
 if(TLDS.indexOf(ext)>=0) add(20,"امتداد نطاق رخيص (."+ext+") شائع في المواقع المزيفة — ليس دليلاً وحده");
 if(HOSTS.some(function(d){return h===d||h.endsWith("."+d);})) add(20,"مستضاف على منصة استضافة عامة تُستعمل كثيراً لصفحات التصيّد — ليس دليلاً وحده");
 if(/^http:\/\//i.test(raw)) add(15,"اتصال غير مشفر (http): أي معطيات تُدخلها تُرسل بدون تشفير");
 if(/(login|verify|otp|confirm|password|connexion|compte|تأكيد|تسجيل)/i.test(path)) add(15,"الصفحة تطلب تسجيل دخول أو تأكيد بيانات على نطاق غير رسمي");
 if(res.score>=70)res.verdict="خطر";else if(res.score>=35)res.verdict="مشتبه فيه";
 return res;
}

function analyzeMessage(text){
 var res={score:0,reasons:[],verdict:"منخفض الخطورة",links:[]};
 var t=String(text||"");
 function add(w,rsn){res.score+=w;res.reasons.push({t:rsn,w:w});}
 function has(re){return re.test(t);}
 var urls=t.match(/(https?:\/\/[^\s<>"']+|www\.[^\s<>"']+)/gi)||[];
 urls.forEach(function(u){var r=analyzeLink(u);res.links.push({url:u,host:r.host,verdict:r.verdict,score:r.score});});
 var worst=null;res.links.forEach(function(l){if(!worst||l.score>worst.score)worst=l;});
 if(worst){
  if(worst.verdict==="خطر")add(70,"الرسالة تحتوي رابطاً خطراً ("+worst.host+")");
  else if(worst.verdict==="مشتبه فيه")add(40,"الرسالة تحتوي رابطاً مشتبهاً فيه ("+worst.host+")");
  else add(10,"الرسالة تحتوي رابطاً ("+worst.host+") لم نجد عنه مؤشرات معروفة بعد");
 }
 if(has(/(otp|رمز التأكيد|رمز التحقق|كود التأكيد|كود التحقق|الرمز السري|code de validation|verification code)/i)&&has(/[أا]رسل|[أا]عطني|[أا]دخل|اكتب|send|donne|share|envoie/i))
  add(70,"يطلب رمز التأكيد (OTP): البنوك وبريد الجزائر لا يطلبان أبداً إرساله — احتيال شبه مؤكد");
 if(has(/(البطاقة الذهبية|رقم البطاقة|16 رقم|كلمة (المرور|السر)|mot de passe|carte)/i)&&has(/[أا]رسل|[أا]عطني|[أا]دخل|اكتب|send|donne|envoie/i))
  add(65,"يطلب معطيات بطاقتك أو كلمة السر: لا تشاركها أبداً مع أي جهة");
 if(has(/(بريد الجزائر|الشرطة|الدرك|الجندار|البنك|حسابك)/i)&&has(/(حجب|إيقاف|تعطيل|قفل|تجميد|block|suspend|blocqu)/i))
  add(55,"تنتحل جهة رسمية وتُهدد بحجب أو تجميد حسابك — الجهات الرسمية تبلّغ عبر قنواتها المعتمدة لا بالرسائل");
 if(has(/(فزت|فوز|جائزة|مبروك|ربحت|gagn|cadeau|prize)/i)&&has(/(دج|دينار|DZD|dinars?|\d{3,})/i))
  add(50,"وعد بفوز أو جائزة مالية مع طلب — الحيلة الأكثر انتشاراً في الجزائر");
 if(has(/(تحويل|ترسل لي|تدفع|دفع|[أا]رسل مبلغ|envoie|virement|payer)/i)&&has(/(دج|دينار|DZD|dinars?|\d{3,})/i))
  add(35,"يطلب تحويل مال (CCP/BaridiMob) — لا تحوّل أي مبلغ لجهة لم تتحقق منها بنفسك");
 if(has(/(فور[أا]|خلال \d+ ?(ساعة|ساعات|يوم|أيام)|اليوم فقط|آخر فرصة|24h|urgent|imm[ée]diat|قبل أن)/i))
  add(20,"يستعمل الاستعجال والضغط على الوقت — أسلوب مألوف في الرسائل الاحتيالية");
 if(has(/(واتساب|whatsapp|اتصل على|اتصل ب|رقم الهاتف|0[567][0-9]{8})/i))
  add(15,"يدفعك للتواصل عبر رقم أو واتساب خارج القنوات الرسمية");
 res.score=Math.min(100,res.score);
 if(res.score>=70)res.verdict="خطر";else if(res.score>=35)res.verdict="مشتبه فيه";
 res.confidence=res.reasons.filter(function(r){return r.w>0;}).length;
 return res;
}
return {analyzeLink:analyzeLink,analyzeMessage:analyzeMessage};
})();
