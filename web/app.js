import { Lump, createRenderer } from "./lump.js";
import { lines } from "./lines.js";

const strings = {
  zh: {
    title: "摆烂心法", name: "摆烂心法", moods: "你现在是哪一种？", tired: "累", numb: "麻", hide: "躲", annoyed: "烦",
    get: "下载", poke: "戳它一下，换一句", in: "吸气", out: "呼气",
    first: ["这是一坨烂泥。\n它扶不上墙，\n也没打算上。", "撑不住的时候戳它一下，它还你一句不废的话。"],
    linger: ["戳了不少下了。\n剩下的在手机里。", "那儿有 200 句，断网也能戳。"],
    relief: "戳完还是难受，\n就缓一缓。",
    breathe: "喘口气", breathe_note: "三种节奏。泥跟着起伏，手机跟着轻轻震。",
    toss: "扔掉一件事", toss_note: "写下来，喂给它。不保存，不上传。",
    sounds: "开点声音", sounds_note: "雨、海、风扇。锁了屏也一直放。",
    tiny: "做件小事", tiny_note: "小到几乎不算事。不做也行。",
    widget: "放到桌面上", widget_note: "桌面上的泥也能戳，不用打开 App。",
    nothing: "没有账号。\n没有上传。\n没有统计。\n没有打卡。",
    nothing_note: "200 句话都装在 App 里，断网也能用。写给它的烦心事，吃掉就没了。",
    privacy: "隐私说明", end: "不急。\n想起来了再装。", get_store: "去 App Store 下载",
    requires: "免费。需要 iPhone，iOS 18 或更新的系统。",
    care: "这不是医疗工具，也替代不了心理咨询。如果低落持续了很久，请找真人聊聊。中国大陆可以打 12356，别的地方看 findahelpline.com。",
    feedback: "反馈问题", source: "源代码", font: "字体：朱雀仿宋",
  },
  en: {
    title: "Let It Be", name: "Let It Be", moods: "Which one are you right now?", tired: "Tired", numb: "Numb", hide: "Hiding", annoyed: "Annoyed",
    get: "Get", poke: "Poke it for another line", in: "Breathe in", out: "Breathe out",
    first: ["This is a lump of mud.\nIt will never be a wall.\nIt's fine with that.", "Poke it on a bad day and it gives you one honest line."],
    linger: ["That's a fair bit of poking.\nThe rest live on your phone.", "All 200 of them. They work offline too."],
    relief: "Still feel bad?\nTake a minute.",
    breathe: "Breathe", breathe_note: "Three rhythms. The mud rises and falls, your phone hums along.",
    toss: "Toss something", toss_note: "Write it down, feed it to the mud. Never saved, never sent.",
    sounds: "Put a sound on", sounds_note: "Rain, sea, a fan. Keeps playing when locked.",
    tiny: "One tiny thing", tiny_note: "So small it barely counts. Skipping it is fine.",
    widget: "On your Home Screen", widget_note: "You can poke it there too, without opening the app.",
    nothing: "No accounts.\nNo uploads.\nNo analytics.\nNo streaks.",
    nothing_note: "All 200 lines live inside the app and work offline. Worries you feed it are gone once they're eaten.",
    privacy: "Privacy", end: "No rush.\nInstall it whenever.", get_store: "Get it on the App Store",
    requires: "Free. For iPhone with iOS 18 or later.",
    care: "This isn't a medical tool and can't replace therapy. If the low has lasted a long time, please talk to a real person. Find a helpline near you at findahelpline.com.",
    feedback: "Report a problem", source: "Source code", font: "Chinese typeface: Zhuque Fangsong",
  },
};

const $ = (id) => document.getElementById(id);
const root = document.documentElement;
const room = $("room");
const canvas = $("stage");
const words = $("words");
const pokeButton = $("poke");
const calmMotion = matchMedia("(prefers-reduced-motion: reduce)");
const prefersDark = matchMedia("(prefers-color-scheme: dark)");

let language = /^zh/i.test(new URLSearchParams(location.search).get("lang") ?? navigator.language) ? "zh" : "en";
let mood = "tired";
let current = strings[language].first;
let pokes = 0;
const seen = new Set();
const t = (key) => strings[language][key];

// 和 App 一样：深夜总是暗的
const isDark = () => {
  const hour = new Date().getHours();
  return prefersDark.matches || hour >= 22 || hour < 5;
};

// ---- 句子 ----

/** 把一段话拆成能单独往下掉的字。英文按词包住，不会从词中间断行。 */
function fill(element, text) {
  element.replaceChildren();
  text.split("\n").forEach((part, index) => {
    if (index) element.append(document.createElement("br"));
    const pieces = language === "en" ? part.split(/( )/) : part.match(/[\w%'’-]+[，。、：；？！”]?|.[，。、：；？！”』」…—]*/gu) ?? [];
    for (const piece of pieces) {
      if (piece === " ") {
        element.append(" ");
        continue;
      }
      const word = document.createElement("span");
      word.className = "word";
      for (const letter of piece) {
        const char = document.createElement("span");
        char.className = "char";
        char.textContent = letter;
        word.append(char);
      }
      element.append(word);
    }
  });
}

function show(line, target) {
  const leaving = words.querySelectorAll(":scope > :not(.leaving)");
  const wrap = document.createElement("div");
  wrap.className = "leaving";
  wrap.setAttribute("aria-hidden", "true");
  wrap.append(...leaving);
  words.querySelectorAll(".leaving").forEach((old) => old.remove());

  const heading = document.createElement("h1");
  const aside = document.createElement("p");
  heading.className = "line";
  aside.className = "aside";
  fill(heading, line[0]);
  fill(aside, line[1]);
  words.replaceChildren(heading, aside, wrap);

  const fades = calmMotion.matches || !target;
  const falling = [...wrap.querySelectorAll(".char")];
  if (fades || !falling.length) {
    wrap.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 250, fill: "forwards" }).finished.then(() => wrap.remove(), () => {});
  } else {
    const boxes = falling.map((char) => char.getBoundingClientRect());
    const landings = falling.map((char, i) => {
      const jitter = Math.random();
      const box = boxes[i];
      const dx = target.x + (jitter - 0.5) * 60 - (box.x + box.width / 2);
      const dy = target.y - (box.y + box.height / 2);
      // 靠下的先松手，每个字的时机都差一点
      const delay = (1 - i / falling.length) * 190 + jitter * 90;
      return char.animate(
        [
          { transform: "none", opacity: 1 },
          { opacity: 1, offset: 0.86 },
          { transform: `translate(${dx}px, ${dy}px) rotate(${(jitter - 0.5) * 2.4}rad) scale(0.45)`, opacity: 0 },
        ],
        { duration: 430, delay, easing: "cubic-bezier(0.55, 0, 0.9, 0.55)", fill: "forwards" },
      ).finished;
    });
    Promise.allSettled(landings).then(() => {
      if (!wrap.isConnected) return;
      wrap.remove();
      lump.gulp();
    });
  }

  const arriving = [...words.querySelectorAll(".line .char, .aside .char")].filter((char) => !wrap.contains(char));
  arriving.forEach((char, i) =>
    char.animate(
      fades ? [{ opacity: 0 }, { opacity: 1 }] : [{ opacity: 0, transform: "translateY(9px)" }, { opacity: 1, transform: "none" }],
      { duration: 380, delay: 400 + (i / arriving.length) * 330, easing: "ease-out", fill: "backwards" },
    ),
  );
}

function draw() {
  pokes += 1;
  if (pokes === 12) return "linger";
  let pool = lines[mood].filter((line) => !seen.has(line));
  if (!pool.length) {
    lines[mood].forEach((line) => seen.delete(line));
    pool = lines[mood].filter((line) => line !== current);
  }
  const line = pool[Math.floor(Math.random() * pool.length)];
  seen.add(line);
  return line;
}

const read = (line) => (line === "linger" || line === "first" ? t(line) : line[language]);

function next(target) {
  current = draw();
  show(read(current), target);
}

// ---- 泥 ----

const lump = new Lump(mood, isDark());
const render = createRenderer(canvas);
if (!render) root.classList.add("no-gl");

let scale = 1;
let visible = true;
let last = 0;
let slow = 0;
let holding = null;
let holdStart = 0;

function layOut() {
  const { clientWidth: width, clientHeight: height } = room;
  const wide = width > 768;
  // 宽屏上泥让到右边，字在左上；窄屏和手机上的 App 一样
  const size = wide ? Math.min(width * 0.47, height * 0.86) : Math.min(width, height * 0.62);
  lump.layout = { x: wide ? 0.66 : 0.5, y: wide ? 0.79 : 0.81, span: (width / size) * (wide ? 3.7 : 4.4) };
  room.style.setProperty("--lump-x", `${lump.layout.x * 100}%`);
  resize();
}

function resize() {
  const { clientWidth: width, clientHeight: height } = room;
  // 像素总数封顶，再按实际帧率往下调：宁可糊一点，不让风扇转
  const density = Math.min(devicePixelRatio, 2, Math.sqrt(1.5e6 / (width * height))) * scale;
  canvas.width = Math.round(width * density);
  canvas.height = Math.round(height * density);
}

function frame(now) {
  if (!visible || document.hidden) {
    last = 0;
    return;
  }
  requestAnimationFrame(frame);
  const busy = holding || lump.lift > 0 || lump.dents.length > 0;
  const elapsed = last ? now - last : 33;
  if (last && !busy && elapsed < 30) return;
  last = now;

  if (elapsed > (busy ? 26 : 48)) slow += 1;
  else slow = Math.max(0, slow - 1);
  if (slow > 14 && scale > 0.4) {
    scale *= 0.82;
    slow = 0;
    resize();
  }

  if (holding === "breathing") {
    const at = ((now - holdStart) / 1000) % 10;
    const inhaling = at < 4;
    lump.guidedBreath = inhaling ? -Math.cos((at / 4) * Math.PI) : Math.cos(((at - 4) / 6) * Math.PI);
    pokeButton.textContent = t(inhaling ? "in" : "out");
  }
  lump.step(elapsed / 1000);
  render(lump.uniforms());
}

function wake() {
  if (render && visible && !document.hidden && !last) requestAnimationFrame(frame);
}

const locate = (event) => {
  const box = canvas.getBoundingClientRect();
  return [(event.clientX - box.x) / box.width, (event.clientY - box.y) / box.height, box.height / box.width];
};

let holdTimer;
canvas.addEventListener("pointerdown", (event) => {
  const hit = lump.hit(...locate(event));
  if (!hit || event.button) return;
  canvas.setPointerCapture(event.pointerId);
  lump.press(hit);
  holding = "pressing";
  holdTimer = setTimeout(() => {
    holding = "breathing";
    holdStart = performance.now();
    words.animate([{ opacity: 1 }, { opacity: 0.25 }], { duration: 600, fill: "forwards", id: "hush" });
  }, 420);
});

function letGo(event) {
  if (!holding) return;
  clearTimeout(holdTimer);
  lump.release();
  if (holding === "breathing") {
    lump.guidedBreath = null;
    pokeButton.textContent = t("poke");
    words.getAnimations().forEach((animation) => animation.cancel());
  } else if (event.type === "pointerup") {
    next({ x: event.clientX, y: event.clientY });
  }
  holding = null;
}
canvas.addEventListener("pointerup", letGo);
canvas.addEventListener("pointercancel", letGo);
canvas.addEventListener("contextmenu", (event) => holding && event.preventDefault());

room.addEventListener("pointermove", (event) => {
  if (event.pointerType !== "mouse") return;
  const at = locate(event);
  lump.look = lump.gazeToward(...at);
  canvas.classList.toggle("over", Boolean(lump.hit(...at)));
});
room.addEventListener("pointerleave", () => (lump.look = null));

pokeButton.addEventListener("click", () => {
  const box = canvas.getBoundingClientRect();
  const { x, y } = lump.layout;
  const at = [x + (Math.random() - 0.5) * 0.1, y - 0.09];
  const hit = lump.hit(...at, box.height / box.width);
  if (hit) {
    lump.press(hit);
    setTimeout(() => lump.release(), 120);
  }
  next({ x: box.x + at[0] * box.width, y: box.y + at[1] * box.height });
});

// ---- 状态、语言、昼夜 ----

const moodButtons = document.querySelectorAll(".moods button");
moodButtons.forEach((button) =>
  button.addEventListener("click", () => {
    mood = button.dataset.mood;
    moodButtons.forEach((other) => other.setAttribute("aria-pressed", String(other === button)));
    lump.mood = mood;
    lump.glanceUp();
    paint();
    next(null);
  }),
);

function paint() {
  root.dataset.mood = mood;
  root.toggleAttribute("data-dark", isDark());
  lump.dark = isDark();
  $("still").src = `/assets/lump-${mood}.webp`;
  document.querySelector('meta[name="theme-color"]').content = getComputedStyle(root).getPropertyValue("--wall").trim();
}

const tabs = [...document.querySelectorAll('[role="tab"]')];
const shot = $("shot");
const shotURL = (screen) => `/assets/${language}-${screen}.webp`;
function select(tab, focus) {
  tabs.forEach((other) => {
    other.setAttribute("aria-selected", String(other === tab));
    other.tabIndex = other === tab ? 0 : -1;
  });
  $("screen").setAttribute("aria-labelledby", tab.id);
  shot.src = shotURL(tab.dataset.screen);
  shot.alt = tab.querySelector("b").textContent;
  if (focus) tab.focus();
}
tabs.forEach((tab, index) => {
  tab.addEventListener("click", () => select(tab));
  tab.addEventListener("keydown", (event) => {
    const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[event.key];
    if (!step) return;
    event.preventDefault();
    select(tabs[(index + step + tabs.length) % tabs.length], true);
  });
});

function translate() {
  root.lang = language === "zh" ? "zh-Hans" : "en";
  document.title = t("title");
  document.querySelectorAll("[data-t]").forEach((element) => {
    const parts = t(element.dataset.t).split("\n");
    element.replaceChildren(...parts.flatMap((part, i) => (i ? [document.createElement("br"), part] : [part])));
  });
  document.querySelector("[data-t-label]").setAttribute("aria-label", t("moods"));
  const button = $("language");
  button.textContent = language === "zh" ? "English" : "中文";
  button.lang = language === "zh" ? "en" : "zh-Hans";
  const [heading, aside] = [words.querySelector(".line"), words.querySelector(".aside")];
  const [text, note] = Array.isArray(current) ? current : read(current);
  fill(heading, text);
  fill(aside, note);
  select(tabs.find((tab) => tab.getAttribute("aria-selected") === "true"));
}
$("language").addEventListener("click", () => {
  language = language === "zh" ? "en" : "zh";
  if (Array.isArray(current)) current = "first";
  translate();
});

prefersDark.addEventListener("change", paint);
setInterval(paint, 60_000);
calmMotion.addEventListener("change", () => (lump.reduceMotion = calmMotion.matches));
new ResizeObserver(layOut).observe(room);
new IntersectionObserver(([entry]) => {
  visible = entry.isIntersecting;
  wake();
}).observe(room);
document.addEventListener("visibilitychange", wake);

current = "first";
lump.reduceMotion = calmMotion.matches;
translate();
paint();
lump.colors = new Lump(mood, isDark()).colors;
layOut();
if (!calmMotion.matches) lump.drop();
wake();
