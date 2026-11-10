/* Basit Collection Admin — chhota sa vanilla JS (koi library nahi) */
(function () {
  "use strict";
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => Array.from(el.querySelectorAll(s));
  const CSRF = document.querySelector('meta[name="csrf"]')?.content || "";
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const ICON = (p) => `<svg class="icon sm" viewBox="0 0 24 24">${p}</svg>`;
  const IC = {
    x: '<path d="M18 6 6 18M6 6l12 12"/>',
    check: '<path d="M20 6 9 17l-5-5"/>',
    alert: '<path d="M12 9v4M12 17h.01"/><circle cx="12" cy="12" r="10"/>',
    trash: '<path d="M3 6h18M8 6V4h8v2M19 6l-1 14H6L5 6"/>',
    star: '<path d="m12 2 3.1 6.3 6.9 1-5 4.9 1.2 6.8L12 17.8 5.8 21l1.2-6.8-5-4.9 6.9-1z"/>',
    left: '<path d="m15 18-6-6 6-6"/>',
  };

  // ---------------- Theme ----------------
  const root = document.documentElement;
  $$("[data-theme-toggle]").forEach((b) =>
    b.addEventListener("click", () => {
      const next = root.dataset.theme === "dark" ? "light" : "dark";
      root.dataset.theme = next;
      try { localStorage.setItem("bc-theme", next); } catch (e) {}
    })
  );

  // ---------------- Sidebar (mobile) ----------------
  $$("[data-menu]").forEach((b) => b.addEventListener("click", () => document.body.classList.toggle("nav-open")));
  $(".scrim")?.addEventListener("click", () => document.body.classList.remove("nav-open"));

  // "/" se search
  document.addEventListener("keydown", (e) => {
    if (e.key === "/" && !/input|textarea|select/i.test(document.activeElement.tagName)) {
      const s = $("#global-search");
      if (s) { e.preventDefault(); s.focus(); }
    }
  });

  // ---------------- Toasts ----------------
  function toast(msg, kind = "success") {
    let box = $(".toasts");
    if (!box) { box = document.createElement("div"); box.className = "toasts"; document.body.appendChild(box); }
    const t = document.createElement("div");
    t.className = "toast " + (kind === "error" ? "error" : "");
    t.innerHTML = `<span class="t-ic">${ICON(kind === "error" ? IC.alert : IC.check)}</span><span>${esc(msg)}</span><button aria-label="Close">${ICON(IC.x)}</button>`;
    t.querySelector("button").onclick = () => t.remove();
    box.appendChild(t);
    setTimeout(() => { t.style.transition = "opacity .3s"; t.style.opacity = "0"; setTimeout(() => t.remove(), 300); }, 4200);
  }
  window.bcToast = toast;
  (window.__FLASH || []).forEach((f) => toast(f.m, f.k));

  // ---------------- Confirm modal ----------------
  function confirmBox({ title, text, yes = "Delete", danger = true }) {
    return new Promise((resolve) => {
      const bg = document.createElement("div");
      bg.className = "modal-bg";
      bg.innerHTML = `<div class="modal" role="dialog" aria-modal="true">
        <div class="m-ic" style="${danger ? "" : "background:var(--navy-light);color:var(--navy)"}"><svg class="icon lg" viewBox="0 0 24 24">${danger ? IC.trash : IC.alert}</svg></div>
        <h3>${esc(title)}</h3><p>${esc(text || "")}</p>
        <div class="row"><button class="btn btn-ghost" data-no>Cancel</button><button class="btn ${danger ? "btn-danger" : "btn-navy"}" data-yes>${esc(yes)}</button></div></div>`;
      const close = (v) => { bg.remove(); document.removeEventListener("keydown", onKey); resolve(v); };
      const onKey = (e) => { if (e.key === "Escape") close(false); };
      bg.addEventListener("click", (e) => { if (e.target === bg) close(false); });
      bg.querySelector("[data-no]").onclick = () => close(false);
      bg.querySelector("[data-yes]").onclick = () => close(true);
      document.addEventListener("keydown", onKey);
      document.body.appendChild(bg);
      bg.querySelector("[data-yes]").focus();
    });
  }
  document.addEventListener("submit", async (e) => {
    const f = e.target;
    if (!f.dataset.confirm || f.dataset.confirmed) return;
    e.preventDefault();
    const ok = await confirmBox({ title: f.dataset.confirm, text: f.dataset.confirmText, yes: f.dataset.confirmYes || "Delete", danger: f.dataset.confirmSafe === undefined });
    if (ok) { f.dataset.confirmed = "1"; f.requestSubmit ? f.requestSubmit(e.submitter) : f.submit(); }
  });

  // Form submit par button "Saving..." (double submit se bachao)
  document.addEventListener("submit", (e) => {
    const f = e.target;
    if (f.dataset.confirm && !f.dataset.confirmed) return;
    const b = e.submitter;
    if (b && b.dataset.loading !== undefined) {
      setTimeout(() => { b.disabled = true; b.innerHTML = `<span class="spinner" style="width:16px;height:16px;border-color:rgba(255,255,255,.4);border-top-color:#fff"></span> Saving…`; }, 0);
    }
  });

  // ---------------- Fetch helper ----------------
  async function post(url, data) {
    const body = data instanceof FormData ? data : new URLSearchParams(data || {});
    const r = await fetch(url, { method: "POST", body, headers: { "x-csrf-token": CSRF, "x-requested-with": "fetch", accept: "application/json" } });
    let j = {};
    try { j = await r.json(); } catch (e) {}
    if (!r.ok) throw new Error(j.error || j.detail || "Something went wrong");
    return j;
  }

  // AJAX switches: <input type=checkbox data-toggle-url="..." data-field="is_active">
  $$("[data-toggle-url]").forEach((cb) =>
    cb.addEventListener("change", async () => {
      const want = cb.checked;
      try {
        const fd = new FormData();
        fd.append("_csrf", CSRF);
        if (cb.dataset.field) fd.append("field", cb.dataset.field);
        const j = await post(cb.dataset.toggleUrl, fd);
        cb.checked = !!j.value;
        toast(cb.dataset.msg ? cb.dataset.msg.split("|")[j.value ? 0 : 1] : "Saved");
        const card = cb.closest("[data-dim]");
        if (card && cb.dataset.field !== "is_featured") card.style.opacity = j.value ? "1" : ".55";
      } catch (err) { cb.checked = !want; toast(err.message, "error"); }
    })
  );

  // "Test connection" jaise buttons: <button data-test-url="..." data-result="#el">
  $$("[data-test-url]").forEach((b) =>
    b.addEventListener("click", async () => {
      const out = $(b.dataset.result);
      const label = b.innerHTML;
      b.disabled = true;
      b.innerHTML = '<span class="spinner" style="width:15px;height:15px"></span> Checking…';
      try {
        const fd = new FormData();
        fd.append("_csrf", CSRF);
        const j = await post(b.dataset.testUrl, fd);
        if (out) out.innerHTML = `<span class="badge ${j.ok ? "b-green" : "b-red"}">${j.ok ? "Connected" : "Failed"}</span> ${esc(j.message)}`;
        toast(j.message, j.ok ? "success" : "error");
      } catch (err) {
        toast(err.message, "error");
      }
      b.disabled = false;
      b.innerHTML = label;
    })
  );

  // Clickable table rows
  $$("tr[data-href]").forEach((tr) =>
    tr.addEventListener("click", (e) => { if (!e.target.closest("a,button,input,label,form")) location.href = tr.dataset.href; })
  );

  // Copy buttons
  $$("[data-copy]").forEach((b) =>
    b.addEventListener("click", () => { navigator.clipboard?.writeText(b.dataset.copy); toast("Copied: " + b.dataset.copy); })
  );

  // Auto-submit selects (filters)
  $$("[data-autosubmit]").forEach((s) => s.addEventListener("change", () => s.form.submit()));

  // ---------------- Image uploader ----------------
  async function uploadFiles(files) {
    const fd = new FormData();
    fd.append("_csrf", CSRF);
    Array.from(files).forEach((f) => fd.append("files", f));
    return (await post("/admin/upload", fd)).urls || [];
  }

  // Multi (product images): <div data-uploader="multi" data-input="#images">
  $$('[data-uploader="multi"]').forEach((wrap) => {
    const input = $(wrap.dataset.input);
    const grid = $(".img-grid", wrap);
    const zone = $(".dropzone", wrap);
    const file = $("input[type=file]", wrap);
    let urls = (input.value || "").split(",").map((s) => s.trim()).filter(Boolean);
    let dragFrom = null;

    function sync() { input.value = urls.join(","); render(); }
    function render() {
      grid.innerHTML = "";
      urls.forEach((u, i) => {
        const d = document.createElement("div");
        d.className = "img-item"; d.draggable = true;
        d.innerHTML = `<img src="${esc(u)}" alt="">${i === 0 ? '<span class="cover">Cover</span>' : ""}
          <div class="acts">${i ? `<button type="button" title="Make cover" data-a="cover">${ICON(IC.star)}</button>` : ""}<button type="button" title="Remove" data-a="rm">${ICON(IC.trash)}</button></div>`;
        d.addEventListener("click", (e) => {
          const a = e.target.closest("button")?.dataset.a;
          if (a === "rm") { urls.splice(i, 1); sync(); }
          if (a === "cover") { urls.unshift(urls.splice(i, 1)[0]); sync(); }
        });
        d.addEventListener("dragstart", () => { dragFrom = i; d.classList.add("dragging"); });
        d.addEventListener("dragend", () => d.classList.remove("dragging"));
        d.addEventListener("dragover", (e) => { e.preventDefault(); d.classList.add("over"); });
        d.addEventListener("dragleave", () => d.classList.remove("over"));
        d.addEventListener("drop", (e) => {
          e.preventDefault(); d.classList.remove("over");
          if (dragFrom === null || dragFrom === i) return;
          const [m] = urls.splice(dragFrom, 1); urls.splice(i, 0, m); dragFrom = null; sync();
        });
        grid.appendChild(d);
      });
      $(".img-count", wrap) && ($(".img-count", wrap).textContent = urls.length ? `${urls.length} image${urls.length > 1 ? "s" : ""} · drag to reorder · first is the cover` : "No images yet");
    }
    async function handle(files) {
      if (!files.length) return;
      const ph = [];
      Array.from(files).forEach(() => { const d = document.createElement("div"); d.className = "img-item loading"; d.innerHTML = '<span class="spinner"></span>'; grid.appendChild(d); ph.push(d); });
      try { urls = urls.concat(await uploadFiles(files)); toast(`${files.length} image(s) uploaded`); }
      catch (err) { toast(err.message, "error"); }
      ph.forEach((d) => d.remove()); sync(); file.value = "";
    }
    zone.addEventListener("click", () => file.click());
    file.addEventListener("change", () => handle(file.files));
    ["dragenter", "dragover"].forEach((ev) => zone.addEventListener(ev, (e) => { e.preventDefault(); zone.classList.add("drag"); }));
    ["dragleave", "drop"].forEach((ev) => zone.addEventListener(ev, (e) => { e.preventDefault(); zone.classList.remove("drag"); }));
    zone.addEventListener("drop", (e) => handle(e.dataTransfer.files));
    render();
  });

  // Single (category / banner): <div data-uploader="single" data-input="#image_url">
  $$('[data-uploader="single"]').forEach((wrap) => {
    const input = $(wrap.dataset.input);
    const zone = $(".dropzone", wrap);
    const file = $("input[type=file]", wrap);
    const prev = $(".single-img", wrap);
    function render() {
      const u = input.value.trim();
      prev.classList.toggle("hide", !u); zone.classList.toggle("hide", !!u);
      if (u) prev.querySelector("img").src = u;
      input.dispatchEvent(new Event("input", { bubbles: true }));
    }
    async function handle(files) {
      if (!files.length) return;
      zone.querySelector(".ic").innerHTML = '<span class="spinner"></span>';
      try { const [u] = await uploadFiles([files[0]]); input.value = u; toast("Image uploaded"); }
      catch (err) { toast(err.message, "error"); }
      zone.querySelector(".ic").innerHTML = '<svg class="icon lg" viewBox="0 0 24 24"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M17 8l-5-5-5 5M12 3v12"/></svg>';
      file.value = ""; render();
    }
    zone.addEventListener("click", () => file.click());
    file.addEventListener("change", () => handle(file.files));
    ["dragenter", "dragover"].forEach((ev) => zone.addEventListener(ev, (e) => { e.preventDefault(); zone.classList.add("drag"); }));
    ["dragleave", "drop"].forEach((ev) => zone.addEventListener(ev, (e) => { e.preventDefault(); zone.classList.remove("drag"); }));
    zone.addEventListener("drop", (e) => handle(e.dataTransfer.files));
    prev.querySelector("[data-a=rm]").addEventListener("click", () => { input.value = ""; render(); });
    prev.querySelector("[data-a=change]").addEventListener("click", () => file.click());
    render();
  });

  // ---------------- Tag inputs (sizes / colors) ----------------
  const SWATCH = {
    white: "#FFFFFF", "off white": "#F8F4EC", cream: "#F3E9D2", beige: "#E3D3B6", black: "#1E1E1E", grey: "#9AA0A6", gray: "#9AA0A6",
    silver: "#C0C4CA", navy: "#1F3A5F", blue: "#2F6FDB", "sky blue": "#7EC8F0", teal: "#14808C", green: "#2E7D5B", mint: "#A8E6CF",
    olive: "#7A7F3A", red: "#D64545", maroon: "#7B1E2B", pink: "#F4A6C0", peach: "#FFC3A0", orange: "#F08A3C", yellow: "#F2C94C",
    mustard: "#D4A017", gold: "#D4AF37", brown: "#8B5A2B", tan: "#C8A27A", purple: "#7E57C2", lavender: "#C7B8EA",
  };
  window.BC_SWATCH = SWATCH;
  $$("[data-tags]").forEach((wrap) => {
    const hidden = $(wrap.dataset.tags);
    const box = $(".tags", wrap);
    const typer = $("input", box);
    const colors = wrap.dataset.kind === "color";
    let vals = (hidden.value || "").split(",").map((s) => s.trim()).filter(Boolean);
    function sync() { hidden.value = vals.join(","); render(); }
    function add(v) {
      v = v.trim().replace(/,/g, "");
      if (!v) return;
      if (colors) v = v.replace(/\b\w/g, (c) => c.toUpperCase());
      if (!vals.some((x) => x.toLowerCase() === v.toLowerCase())) vals.push(v);
      sync();
    }
    function render() {
      $$(".tag", box).forEach((t) => t.remove());
      vals.forEach((v, i) => {
        const t = document.createElement("span");
        t.className = "tag";
        const sw = colors && SWATCH[v.toLowerCase()];
        t.innerHTML = `${sw ? `<i class="sw" style="background:${sw}"></i>` : ""}${esc(v)}<button type="button" aria-label="Remove">${ICON(IC.x)}</button>`;
        t.querySelector("button").onclick = (e) => { e.stopPropagation(); vals.splice(i, 1); sync(); };
        box.insertBefore(t, typer);
      });
    }
    box.addEventListener("click", () => typer.focus());
    typer.addEventListener("keydown", (e) => {
      if (e.key === "Enter" || e.key === ",") { e.preventDefault(); add(typer.value); typer.value = ""; }
      else if (e.key === "Backspace" && !typer.value && vals.length) { vals.pop(); sync(); }
    });
    typer.addEventListener("blur", () => { if (typer.value.trim()) { add(typer.value); typer.value = ""; } });
    $$("[data-preset]", wrap).forEach((b) => b.addEventListener("click", () => { b.dataset.preset.split(",").forEach(add); }));
    $$("[data-add]", wrap).forEach((b) => b.addEventListener("click", () => add(b.dataset.add)));
    wrap.addEventListener("clear-tags", () => { vals = []; sync(); });
    $$("[data-clear]", wrap).forEach((b) => b.addEventListener("click", () => { vals = []; sync(); }));
    render();
  });

  // ---------------- Bulk select (products) ----------------
  const bulk = $("#bulkbar");
  if (bulk) {
    const boxes = $$("input[data-bulk]");
    const all = $("#bulk-all");
    const upd = () => {
      const n = boxes.filter((b) => b.checked).length;
      bulk.classList.toggle("hide", !n);
      $("#bulk-n").textContent = n;
      if (all) all.checked = n && n === boxes.length;
    };
    boxes.forEach((b) => b.addEventListener("change", upd));
    all?.addEventListener("change", () => { boxes.forEach((b) => (b.checked = all.checked)); upd(); });
    $("#bulk-clear")?.addEventListener("click", () => { boxes.forEach((b) => (b.checked = false)); upd(); });
  }

  // ---------------- Charts ----------------
  function money(v) { return "Rs " + Math.round(v).toLocaleString("en-US"); }
  function short(v) { return v >= 1e6 ? (v / 1e6).toFixed(1) + "M" : v >= 1e3 ? (v / 1e3).toFixed(v >= 1e4 ? 0 : 1) + "k" : Math.round(v); }

  $$("[data-chart]").forEach((el) => {
    const data = JSON.parse(el.dataset.chart);
    const W = 700, H = 240, pl = 44, pr = 10, pt = 14, pb = 28;
    const iw = W - pl - pr, ih = H - pt - pb;
    const maxS = Math.max(1, ...data.map((d) => d.sales));
    const maxO = Math.max(1, ...data.map((d) => d.orders));
    const nice = (m) => { const p = Math.pow(10, Math.floor(Math.log10(m))); return Math.ceil(m / p) * p; };
    const top = nice(maxS);
    const bw = (iw / data.length) * 0.56;
    const x = (i) => pl + (iw / data.length) * (i + 0.5);
    const ys = (v) => pt + ih - (v / top) * ih;
    const yo = (v) => pt + ih - (v / (maxO * 1.15)) * ih;
    let g = "";
    for (let i = 0; i <= 4; i++) {
      const v = (top / 4) * i, y = ys(v);
      g += `<line x1="${pl}" x2="${W - pr}" y1="${y}" y2="${y}" stroke="var(--border)" stroke-dasharray="${i ? "4 4" : ""}"/>`;
      g += `<text x="${pl - 8}" y="${y + 4}" text-anchor="end" font-size="11" fill="var(--faint)">${short(v)}</text>`;
    }
    let bars = "", labels = "";
    data.forEach((d, i) => {
      const h = Math.max(d.sales ? 3 : 0, (d.sales / top) * ih);
      bars += `<rect x="${x(i) - bw / 2}" y="${pt + ih - h}" width="${bw}" height="${h}" rx="6" fill="url(#gb)" data-i="${i}"/>`;
      if (data.length <= 16 && (i % 2 === 0 || data.length <= 8)) labels += `<text x="${x(i)}" y="${H - 8}" text-anchor="middle" font-size="11" fill="var(--faint)">${d.label}</text>`;
    });
    const pts = data.map((d, i) => `${x(i)},${yo(d.orders)}`).join(" ");
    const dots = data.map((d, i) => `<circle cx="${x(i)}" cy="${yo(d.orders)}" r="3.5" fill="var(--surface)" stroke="var(--navy-2)" stroke-width="2"/>`).join("");
    const hits = data.map((d, i) => `<rect x="${x(i) - iw / data.length / 2}" y="${pt}" width="${iw / data.length}" height="${ih}" fill="transparent" data-i="${i}"/>`).join("");
    el.innerHTML = `<svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none">
      <defs><linearGradient id="gb" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E07A5F"/><stop offset="1" stop-color="#F2A65A" stop-opacity=".55"/></linearGradient></defs>
      ${g}${bars}<polyline points="${pts}" fill="none" stroke="var(--navy-2)" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>${dots}${labels}${hits}</svg><div class="tip"></div>`;
    const tip = $(".tip", el);
    el.addEventListener("mousemove", (e) => {
      const i = e.target.dataset?.i;
      if (i === undefined) { tip.style.opacity = 0; return; }
      const d = data[+i], r = el.getBoundingClientRect();
      tip.innerHTML = `<span style="opacity:.7">${d.day}, ${d.label}</span><b>${money(d.sales)}</b>${d.orders} order${d.orders === 1 ? "" : "s"}`;
      tip.style.left = ((x(+i) / W) * r.width) + "px";
      tip.style.top = ((ys(d.sales) / H) * r.height) + "px";
      tip.style.opacity = 1;
    });
    el.addEventListener("mouseleave", () => (tip.style.opacity = 0));
  });

  $$("[data-donut]").forEach((el) => {
    const parts = JSON.parse(el.dataset.donut).filter((p) => p.v > 0);
    const total = parts.reduce((s, p) => s + p.v, 0);
    const R = 54, C = 2 * Math.PI * R;
    let off = 0, segs = "";
    parts.forEach((p) => {
      const len = (p.v / total) * C;
      segs += `<circle r="${R}" cx="70" cy="70" fill="none" stroke="${p.c}" stroke-width="16" stroke-dasharray="${len} ${C - len}" stroke-dashoffset="${-off}" transform="rotate(-90 70 70)"/>`;
      off += len;
    });
    el.innerHTML = `<svg viewBox="0 0 140 140" width="140" height="140">
      <circle r="${R}" cx="70" cy="70" fill="none" stroke="var(--surface-2)" stroke-width="16"/>${segs}
      <text x="70" y="68" text-anchor="middle" font-size="22" font-weight="700" fill="var(--text)">${total}</text>
      <text x="70" y="86" text-anchor="middle" font-size="10" fill="var(--muted)">orders</text></svg>`;
  });

  // ---------------- Banner live preview ----------------
  const bform = $("#banner-form");
  if (bform) {
    const pv = $("#bprev");
    const link = () => bform.querySelector("input[name=link]:checked")?.value || "none";
    const upd = () => {
      const t = bform.elements["title"].value || "Banner title";
      const s = bform.elements["subtitle"].value;
      const img = bform.elements["image_url"].value;
      const code = link() === "promo" ? bform.elements["promo_code"].value.toUpperCase() : "";
      pv.querySelector("h4").textContent = t;
      pv.querySelector("p").textContent = s;
      pv.querySelector("p").classList.toggle("hide", !s);
      pv.querySelector(".code").textContent = "CODE: " + code;
      pv.querySelector(".code").classList.toggle("hide", !code);
      pv.querySelector(".cta").textContent = code ? "Copy Code →" : "Shop Now →";
      const im = pv.querySelector("img");
      im.classList.toggle("hide", !img); pv.querySelector(".shade").classList.toggle("hide", !img);
      if (img) im.src = img;
      $$("[data-link-show]").forEach((d) => d.classList.toggle("hide", d.dataset.linkShow !== link()));
    };
    bform.addEventListener("input", upd);
    bform.addEventListener("change", upd);
    upd();
  }

  // ---------------- Promo form ----------------
  const pform = $("#promo-form");
  if (pform) {
    const upd = () => {
      const fixed = pform.querySelector("input[name=discount_type]:checked")?.value === "fixed";
      $("#val-addon").textContent = fixed ? "Rs" : "%";
      $("#max-wrap").classList.toggle("hide", fixed);
      const v = pform.elements["value"].value || "0";
      $("#t-big").textContent = fixed ? "Rs " + Number(v).toLocaleString("en-US") : v + "%";
      $("#t-code").textContent = (pform.elements["code"].value || "CODE").toUpperCase();
      $("#t-desc").textContent = pform.elements["description"].value || "Discount on your order";
      const min = Number(pform.elements["min_order_amount"].value || 0);
      $("#t-min").textContent = min ? "Min. order Rs " + min.toLocaleString("en-US") : "No minimum order";
    };
    pform.addEventListener("input", upd);
    pform.addEventListener("change", upd);
    $("#gen-code")?.addEventListener("click", () => {
      const a = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
      pform.elements["code"].value = Array.from({ length: 8 }, () => a[Math.floor(Math.random() * a.length)]).join("");
      upd();
    });
    upd();
  }

  // ---------------- Product form: live price preview ----------------
  const prform = $("#product-form");
  if (prform) {
    const upd = () => {
      const p = Number(prform.elements["price"].value || 0), s = Number(prform.elements["sale_price"].value || 0);
      const el = $("#sale-info");
      if (s && p && s < p) { el.innerHTML = `<span class="badge b-coral plain">-${Math.round(((p - s) / p) * 100)}% OFF</span> Customers save ${money(p - s)}`; el.classList.remove("hide"); }
      else if (s && p && s >= p) { el.innerHTML = `<span class="badge b-red plain">Sale price must be lower than the price</span>`; el.classList.remove("hide"); }
      else el.classList.add("hide");
      $("#sale-end-wrap").classList.toggle("hide", !s);
    };
    prform.addEventListener("input", upd);
    upd();
    // Ctrl+S se save
    document.addEventListener("keydown", (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "s") { e.preventDefault(); prform.requestSubmit($("#save-btn")); }
    });
  }

  // Unsaved changes warning (forms with data-dirty)
  $$("form[data-dirty]").forEach((f) => {
    let dirty = false;
    f.addEventListener("input", () => (dirty = true));
    f.addEventListener("submit", () => (dirty = false));
    window.addEventListener("beforeunload", (e) => { if (dirty) { e.preventDefault(); e.returnValue = ""; } });
  });
})();
