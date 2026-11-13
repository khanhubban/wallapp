/* StillScenes site motion. Vanilla, no dependencies.
 * Everything here is progressive: without JS the pages are fully readable,
 * and with prefers-reduced-motion the scroll-linked movement is switched off. */
(() => {
  const root = document.documentElement;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  const fine = matchMedia('(hover: hover) and (pointer: fine)');
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

  // ---------- entrance ----------
  requestAnimationFrame(() => requestAnimationFrame(() => root.classList.add('is-loaded')));

  // ---------- marquee: duplicate each track once so translateX(-50%) loops seamlessly ----------
  $$('.marquee__track').forEach((t) => {
    [...t.children].forEach((c) => { const k = c.cloneNode(true); k.setAttribute('aria-hidden', 'true'); t.appendChild(k); });
  });

  // ---------- reveal on enter ----------
  const revealIO = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) { e.target.classList.add('is-in'); revealIO.unobserve(e.target); }
  }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
  $$('[data-reveal]').forEach((el) => revealIO.observe(el));

  // ---------- nav: hide on scroll down, show on scroll up; scroll-spy ----------
  const nav = $('[data-nav]');
  let lastY = scrollY;
  const spyLinks = $$('[data-spy]');
  const spyTargets = spyLinks.map((a) => document.getElementById(a.dataset.spy)).filter(Boolean);

  // ---------- manifesto: split words ----------
  const words = $('[data-words]');
  let wordEls = [];
  if (words) {
    words.innerHTML = words.textContent.trim().split(/\s+/).map((w) => `<span class="w">${w}</span>`).join(' ');
    wordEls = $$('.w', words);
  }

  // ---------- scroll-linked frame ----------
  const hero = $('[data-hero]');
  const story = $('[data-story]');
  const closing = $('[data-closing]');
  const manifesto = $('[data-manifesto]');
  const progressBar = $('[data-progress]');
  let ticking = false;

  function frame() {
    ticking = false;
    const y = scrollY, vh = innerHeight;

    if (nav) {
      const goingDown = y > lastY + 4, goingUp = y < lastY - 4;
      if (y > 140 && goingDown) nav.classList.add('nav--hidden');
      else if (goingUp || y < 140) nav.classList.remove('nav--hidden');
      nav.classList.toggle('nav--solid', y > 40);
      lastY = y;
    }

    if (spyTargets.length) {
      let active = null;
      for (const t of spyTargets) { const r = t.getBoundingClientRect(); if (r.top < vh * 0.45 && r.bottom > vh * 0.45) active = t.id; }
      spyLinks.forEach((a) => a.toggleAttribute('aria-current', a.dataset.spy === active));
    }

    if (progressBar) {
      const max = document.documentElement.scrollHeight - vh;
      progressBar.style.transform = `scaleX(${max > 0 ? clamp(y / max) : 0})`;
    }

    if (reduce.matches) return;

    if (hero) {
      const h = hero.offsetHeight;
      if (y < h * 1.2) hero.style.setProperty('--sy', String(Math.round(y)));
      hero.style.setProperty('--fade', String(clamp(1 - y / (h * 0.7))));
    }

    if (manifesto && wordEls.length) {
      const r = manifesto.getBoundingClientRect();
      // 0 when the block's top reaches 85% of the viewport, 1 when its bottom reaches 45%
      const p = clamp((vh * 0.85 - r.top) / (r.height + vh * 0.4));
      const lit = Math.round(p * wordEls.length);
      wordEls.forEach((w, i) => w.classList.toggle('lit', i < lit));
    }

    if (story) {
      const r = story.getBoundingClientRect();
      const total = story.offsetHeight - vh;
      const p = clamp(-r.top / total);
      const steps = Number(getComputedStyle(story).getPropertyValue('--steps')) || 4;
      const step = Math.min(steps - 1, Math.floor(p * steps));
      if (story.dataset.active !== String(step)) story.dataset.active = String(step);
      story.style.setProperty('--p', p.toFixed(4));
    }

    if (closing) {
      const r = closing.getBoundingClientRect();
      closing.style.setProperty('--rise', clamp((vh - r.top) / (vh + r.height * 0.4)).toFixed(4));
    }
  }
  const onScroll = () => { if (!ticking) { ticking = true; requestAnimationFrame(frame); } };
  addEventListener('scroll', onScroll, { passive: true });
  addEventListener('resize', onScroll);
  frame();

  // reduced motion: show the story's steps as a plain stepper driven by visibility instead
  if (story && reduce.matches) story.dataset.active = '3';

  // ---------- hero pointer parallax ----------
  if (hero && fine.matches && !reduce.matches) {
    let tx = 0, ty = 0, cx = 0, cy = 0, raf = 0;
    const loop = () => {
      cx += (tx - cx) * 0.08; cy += (ty - cy) * 0.08;
      hero.style.setProperty('--mx', cx.toFixed(4));
      hero.style.setProperty('--my', cy.toFixed(4));
      raf = Math.abs(tx - cx) + Math.abs(ty - cy) > 0.001 ? requestAnimationFrame(loop) : 0;
    };
    hero.addEventListener('pointermove', (e) => {
      const r = hero.getBoundingClientRect();
      tx = (e.clientX - r.left) / r.width * 2 - 1; ty = (e.clientY - r.top) / r.height * 2 - 1;
      if (!raf) raf = requestAnimationFrame(loop);
    });
    hero.addEventListener('pointerleave', () => { tx = 0; ty = 0; if (!raf) raf = requestAnimationFrame(loop); });
  }

  // ---------- starfield ----------
  const canvas = $('[data-stars]');
  if (canvas) {
    const ctx = canvas.getContext('2d');
    let stars = [], w = 0, h = 0, dpr = 1, running = false, raf = 0;
    const seed = () => {
      dpr = Math.min(2, devicePixelRatio || 1);
      w = canvas.clientWidth; h = canvas.clientHeight;
      canvas.width = w * dpr; canvas.height = h * dpr;
      const n = Math.round((w * h) / 6500);
      stars = Array.from({ length: n }, () => ({
        x: Math.random() * w, y: Math.random() * h,
        r: Math.random() < 0.08 ? 1.3 : Math.random() * 0.8 + 0.3,
        a: Math.random() * 0.6 + 0.2, s: Math.random() * 1.5 + 0.4, o: Math.random() * Math.PI * 2,
      }));
    };
    const draw = (t) => {
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, w, h);
      for (const s of stars) {
        const tw = reduce.matches ? 1 : 0.65 + 0.35 * Math.sin(t / 1000 * s.s + s.o);
        ctx.globalAlpha = s.a * tw;
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2); ctx.fill();
      }
      if (running && !reduce.matches) raf = requestAnimationFrame(draw);
    };
    seed(); draw(0);
    new IntersectionObserver(([e]) => {
      running = e.isIntersecting;
      if (running && !reduce.matches) { cancelAnimationFrame(raf); raf = requestAnimationFrame(draw); }
    }).observe(canvas);
    let rt; addEventListener('resize', () => { clearTimeout(rt); rt = setTimeout(() => { seed(); draw(performance.now()); }, 150); });
  }

  // ---------- try one on ----------
  const tryPhone = $('[data-try-phone]');
  if (tryPhone) {
    const screen = $('[data-try-screen]');
    const now = $('[data-now]');
    let busy = false;
    $$('.seg__btn').forEach((b) => b.addEventListener('click', () => {
      $$('.seg__btn').forEach((x) => x.setAttribute('aria-pressed', String(x === b)));
      tryPhone.classList.toggle('is-lock', b.dataset.mode === 'lock');
      tryPhone.classList.toggle('is-home', b.dataset.mode === 'home');
    }));
    $$('.swatch').forEach((btn) => btn.addEventListener('click', (ev) => {
      if (busy || btn.getAttribute('aria-pressed') === 'true') return;
      $$('.swatch').forEach((x) => x.setAttribute('aria-pressed', String(x === btn)));
      now.innerHTML = `<b>${btn.dataset.label}</b> · ${btn.dataset.credit}`;
      const next = new Image();
      next.className = 'layer layer--in';
      next.alt = '';
      next.src = `/img/${btn.dataset.src}@2x.webp`;
      // sweep from the side of the phone nearest the tapped swatch
      const pr = tryPhone.getBoundingClientRect(), br = btn.getBoundingClientRect();
      const ox = clamp((br.left + br.width / 2 - pr.left) / pr.width, -0.2, 1.2) * 100;
      next.style.setProperty('--ox', `${ox}%`);
      const old = $$('.layer', screen);
      const swap = () => {
        busy = true;
        old[old.length - 1].after(next);
        if (reduce.matches) { old.forEach((o) => o.remove()); next.classList.remove('layer--in'); busy = false; return; }
        requestAnimationFrame(() => requestAnimationFrame(() => next.classList.add('layer--go')));
        next.addEventListener('transitionend', () => { old.forEach((o) => o.remove()); next.classList.remove('layer--in', 'layer--go'); busy = false; }, { once: true });
        setTimeout(() => { if (busy) { old.forEach((o) => o.remove()); next.classList.remove('layer--in', 'layer--go'); busy = false; } }, 1400);
      };
      next.decode ? next.decode().then(swap, swap) : (next.onload = swap);
    }));
  }

  // ---------- table of contents scroll-spy (privacy / terms) ----------
  const toc = $$('.toc a[href^="#"]');
  if (toc.length) {
    const heads = toc.map((a) => document.getElementById(a.getAttribute('href').slice(1))).filter(Boolean);
    let pending = false;
    const spy = () => {
      pending = false;
      let current = heads[0];
      for (const h of heads) if (h.getBoundingClientRect().top < innerHeight * 0.3) current = h;
      toc.forEach((a) => a.toggleAttribute('aria-current', a.getAttribute('href') === `#${current.id}`));
    };
    addEventListener('scroll', () => { if (!pending) { pending = true; requestAnimationFrame(spy); } }, { passive: true });
    spy();
  }
})();
