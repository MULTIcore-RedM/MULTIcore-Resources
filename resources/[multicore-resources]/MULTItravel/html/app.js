/* MULTItravel screens (GPL v3, part of MULTIcore by RINGO (RINGOscripting)).
   Lua owns the data: this page draws what the server sent and asks Lua to
   buy a ticket or hand one back. It never changes money or tickets itself;
   the server's answer (a fresh state) redraws it. Times from the server are
   in seconds of the server's clock; the page counts them down by itself. */
(function () {
    'use strict';

    var RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'MULTItravel';
    var $ = function (id) { return document.getElementById(id); };

    var st = {
        locale: {}, lang: 'en', sign: '$', skipKey: 'J',
        open: false, s: null, sel: 0, busy: false,
        offset: 0,          // server time - local time (seconds), ferry screens
        cooldownEnd: 0,     // local ms when the coach cooldown ends
        travel: null        // { start, total } while the ferry card shows
    };

    // ---------- words ----------
    function L(key) {
        var s = st.locale[key];
        if (s === undefined) return key;
        var args = Array.prototype.slice.call(arguments, 1);
        return String(s).replace(/%[sd]/g, function (m) { return args.length ? args.shift() : m; });
    }
    function applyStatic() {
        document.querySelectorAll('[data-l]').forEach(function (el) { el.textContent = L(el.getAttribute('data-l')); });
        $('app').classList.toggle('mc-cyrillic', /^(ru|uk|bg|el|zh|ja|ko|ar|th|vi)$/.test(st.lang));
    }

    function post(name, data) {
        return fetch('https://' + RES + '/' + name, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data || {})
        }).then(function (r) { return r.json(); }).catch(function () { return {}; });
    }

    function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
    function num(n) { n = Number(n); return isFinite(n) ? n : 0; }
    // game money: $12 with small raised cents
    function money(n) {
        n = Math.round(num(n) * 100) / 100;
        var whole = Math.floor(n), cents = Math.round((n - whole) * 100);
        return esc(st.sign) + whole + '<span class="mc-cents">' + (cents < 10 ? '0' : '') + cents + '</span>';
    }
    // m:ss or h:mm:ss
    function clock(sec) {
        sec = Math.max(0, Math.floor(num(sec)));
        var h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), s = sec % 60;
        var ss = (s < 10 ? '0' : '') + s;
        if (h > 0) return h + ':' + (m < 10 ? '0' : '') + m + ':' + ss;
        return m + ':' + ss;
    }
    function serverNow() { return Date.now() / 1000 + st.offset; }
    function until(t) { return clock(num(t) - serverNow()); }

    // ---------- what is shown ----------
    function isFerry() { return st.s && st.s.kind === 'ferry'; }
    function rows() { return (st.s && st.s.dests) || []; }
    function current() { return rows()[st.sel] || null; }
    function cooldownLeft() { return Math.max(0, Math.ceil((st.cooldownEnd - Date.now()) / 1000)); }

    function rowSub(d) {
        if (isFerry()) return d.at ? L('ui_next_ferry', until(d.at)) : '';
        var sub = L('ui_km_min', d.km, d.minutes);
        if (d.seats) sub += ' &middot; ' + esc(L('ui_seats', d.seats));
        return sub;
    }

    function renderList() {
        var list = rows(), html = '';
        if (st.sel >= list.length) st.sel = Math.max(0, list.length - 1);
        list.forEach(function (d, i) {
            var cls = 'mc-row mt-row' + (i === st.sel ? ' active' : '') + (num(d.price) > num(st.s.cash) ? ' cant' : '');
            html += '<div class="' + cls + '" data-i="' + i + '">'
                + '<div class="mt-text"><div class="mt-label">' + esc(d.label) + '</div><div class="mt-sub" data-sub="' + i + '">' + rowSub(d) + '</div></div>'
                + '<div class="mc-money mt-price">' + money(d.price) + '</div></div>';
        });
        if (!list.length) html = '<div class="mt-empty">' + esc(L('ui_nothing')) + '</div>';
        $('list').innerHTML = html;
        var a = $('list').querySelector('.mt-row.active');
        if (a && a.scrollIntoView) a.scrollIntoView({ block: 'nearest' });
    }

    // the reason the Buy button is off, or ''
    function blocker(d) {
        if (!d) return '';
        if (st.s.travelling) return L('ui_travelling');
        if (isFerry() && st.s.ticket) return L('ui_have_ticket');
        if (!isFerry() && cooldownLeft() > 0) return L('ui_cooldown', clock(cooldownLeft()));
        if (num(d.price) > num(st.s.cash) + 1e-9) return L('ui_cant_afford');
        return '';
    }

    function renderDetail() {
        var d = current(), det = $('detail');
        det.classList.toggle('none', !d);
        if (!d) { $('dName').textContent = ''; $('dNote').textContent = ''; $('dCant').classList.add('mc-hidden'); return; }
        $('dName').textContent = d.label;
        if (isFerry()) $('dNote').textContent = d.at ? L('ui_next_ferry', until(d.at)) : '';
        else $('dNote').textContent = st.s.skip ? L('ui_skip_note', st.skipKey) : '';
        $('dPrice').innerHTML = money(d.price);
        var why = blocker(d);
        $('dTotalLine').classList.toggle('cant', num(d.price) > num(st.s.cash) + 1e-9);
        $('dCant').textContent = why;
        $('dCant').classList.toggle('mc-hidden', !why);
        $('dGo').disabled = !!why || st.busy;
    }

    function renderFerry() {
        var f = isFerry();
        $('ferryInfo').classList.toggle('mc-hidden', !f);
        if (!f) return;
        var w = st.s.where || {};
        $('where').textContent = w.kind === 'dock'
            ? L('ui_where_dock', w.at, w.next, until(w.till))
            : L('ui_where_travel', w.from, w.to, until(w.till));
        var html = '';
        (st.s.departures || []).forEach(function (d) {
            html += '<div class="mt-time"><span>' + esc(L('ui_dep_to', d.to)) + '</span><span class="mt-in">' + esc(until(d.at)) + '</span></div>';
        });
        $('times').innerHTML = html;
        var t = st.s.ticket;
        $('ticket').classList.toggle('mc-hidden', !t);
        if (t) {
            $('tName').textContent = L('ui_your_ticket', t.from, t.to);
            $('tSub').textContent = t.riding ? L('ui_ticket_riding') : (t.at ? L('ui_ticket_wait', t.wait, until(t.at)) : '');
            $('tBack').classList.toggle('mc-hidden', !st.s.refund || t.riding);
            $('tBack').disabled = st.busy;
        }
    }

    function render() {
        if (!st.s) return;
        $('kind').textContent = L(isFerry() ? 'ui_ferry' : 'ui_coach');
        $('title').textContent = st.s.label || '';
        fitTitle($('title'));
        $('cash').innerHTML = money(st.s.cash);
        renderFerry();
        renderList();
        renderDetail();
    }

    // the countdowns tick without a new state from the server
    function tick() {
        if (st.open && st.s) {
            if (isFerry()) {
                renderFerry();
                rows().forEach(function (d, i) {
                    var el = document.querySelector('[data-sub="' + i + '"]');
                    if (el) el.innerHTML = rowSub(d);
                });
            }
            renderDetail();
        }
        if (st.travel) {
            var done = Math.min(1, (Date.now() - st.travel.start) / (st.travel.total * 1000));
            $('vFill').style.width = (done * 100).toFixed(1) + '%';
            $('vLeft').textContent = L('ui_time_left', clock(st.travel.total * (1 - done)));
        }
    }
    setInterval(tick, 500);

    // long names shrink to fit the column (one line, like the game)
    function fitTitle(el) {
        el.style.fontSize = '';
        var size = parseFloat(getComputedStyle(el).fontSize), min = size * 0.55;
        while (el.scrollWidth > el.clientWidth + 1 && size > min) { size -= 1; el.style.fontSize = size + 'px'; }
    }

    function select(i) {
        var n = rows().length;
        if (!n) return;
        st.sel = Math.max(0, Math.min(n - 1, i));
        renderList();
        renderDetail();
    }

    function setState(s, keep) {
        var oldId = keep ? (current() || {}).id : null;
        st.s = s;
        if (s.now !== undefined) st.offset = num(s.now) - Date.now() / 1000;
        if (s.kind === 'coach') st.cooldownEnd = Date.now() + num(s.cooldown) * 1000;
        st.sel = 0;
        if (oldId) {
            var idx = rows().map(function (r) { return r.id; }).indexOf(oldId);
            if (idx >= 0) st.sel = idx;
        }
        render();
    }

    // ---------- buy / hand back ----------
    function go() {
        var d = current();
        if (!d || st.busy || $('dGo').disabled) return;
        st.busy = true;
        renderDetail();
        post('buy', { to: d.id }).then(function (r) {
            st.busy = false;
            if (r && r.state && st.open) setState(r.state, true);
            else renderDetail();
        });
    }
    function giveBack() {
        if (st.busy || !isFerry()) return;
        st.busy = true;
        renderFerry();
        post('giveBack').then(function (r) {
            st.busy = false;
            if (r && r.state && st.open) setState(r.state, true);
            else render();
        });
    }

    // ---------- input ----------
    $('list').addEventListener('click', function (e) {
        var r = e.target.closest('.mt-row');
        if (r) select(num(r.getAttribute('data-i')));
    });
    $('list').addEventListener('dblclick', function (e) {
        if (e.target.closest('.mt-row')) go();
    });
    $('dGo').onclick = go;
    $('tBack').onclick = giveBack;

    document.addEventListener('keydown', function (e) {
        if (!st.open) return;
        if (e.key === 'Escape' || e.key === 'Backspace') { close(true); return; }
        if (e.key === 'Enter') { go(); e.preventDefault(); return; }
        if (e.key === 'ArrowUp') { select(st.sel - 1); e.preventDefault(); }
        else if (e.key === 'ArrowDown') { select(st.sel + 1); e.preventDefault(); }
    });

    // ---------- messages from Lua ----------
    function setup(d) {
        st.locale = d.locale || st.locale;
        st.lang = d.lang || st.lang;
        st.sign = d.sign !== undefined ? d.sign : st.sign;
        st.skipKey = d.skipKey || st.skipKey;
        $('rKey').textContent = st.skipKey;
        applyStatic();
    }
    function open(d) {
        st.open = true; st.busy = false; st.sel = 0;
        $('screen').classList.remove('mc-hidden');
        setState(d.state, false);
    }
    function close(tell) {
        if (!st.open) return;
        st.open = false;
        $('screen').classList.add('mc-hidden');
        if (tell) post('close');
    }
    function ride(d) {
        $('ride').classList.toggle('mc-hidden', !d.show);
        if (!d.show) return;
        $('rTitle').textContent = L('ui_ride_to', d.to);
        if (d.state === 'boarding') $('rSub').textContent = L('ui_ride_leaves', num(d.left));
        else $('rSub').textContent = d.km !== undefined ? L('ui_ride_km', d.km) : '';
        $('rSkip').classList.toggle('mc-hidden', !d.skip);
    }
    function travel(d) {
        $('travel').classList.toggle('mc-hidden', !d.show);
        if (!d.show) { st.travel = null; return; }
        st.travel = { start: Date.now(), total: Math.max(1, num(d.seconds)) };
        $('vTitle').textContent = L('ui_travel_title', d.to);
        $('vFill').style.width = '0%';
        tick();
    }
    function countdown(d) {
        $('countdown').classList.toggle('mc-hidden', !d.show);
        $('countdown').textContent = d.show ? (d.text || '') : '';
    }

    window.addEventListener('message', function (e) {
        var d = e.data || {};
        if (d.action === 'setup') setup(d);
        else if (d.action === 'open') open(d);
        else if (d.action === 'close') close(false);
        else if (d.action === 'ride') ride(d);
        else if (d.action === 'travel') travel(d);
        else if (d.action === 'countdown') countdown(d);
    });

    window.MULTItravel = { select: select }; // for the preview mock
})();
