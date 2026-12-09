/* MULTIpoker table screen (GPL v3, part of MULTIcore by RINGO (RINGOscripting)).
   Lua owns the data: this page draws what the server sent and asks Lua to
   act, sit down, add chips or leave. It never changes chips itself; the
   server's next state redraws it. Money arrives in whole cents. */
(function () {
    'use strict';

    var RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'MULTIpoker';
    var $ = function (id) { return document.getElementById(id); };
    var SUIT = { c: '♣', d: '♦', h: '♥', s: '♠' };

    var st = {
        locale: {}, lang: 'en', sign: '$', focusKey: 'X',
        seated: false, focused: false, s: null,
        buy: null,          // { mode, info } while the buy-in screen is open
        asking: false, busy: false,
        raiseTo: 0, turnEnd: 0, turnTotal: 1, turnSeat: null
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
        $('hintKey').textContent = st.focusKey;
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
    // game money from cents: $12 with small raised cents
    function money(c) {
        c = Math.round(num(c));
        var whole = Math.floor(c / 100), cents = c - whole * 100;
        return esc(st.sign) + whole + '<span class="mc-cents">' + (cents < 10 ? '0' : '') + cents + '</span>';
    }
    function plain(c) { c = Math.round(num(c)); return st.sign + (c / 100).toFixed(2); }
    function toCents(dollars) { var v = parseFloat(dollars); return isFinite(v) ? Math.round(v * 100) : 0; }
    function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }

    // ---------- cards ----------
    function cardHtml(code, size) {
        var cls = 'mp-card' + (size ? ' ' + size : '');
        if (code === 'back') return '<div class="' + cls + ' back"></div>';
        if (!code) return '<div class="' + cls + ' slot"></div>';
        var r = code.charAt(0), s = code.charAt(1);
        if (r === 'T') r = '10';
        if (s === 'd' || s === 'h') cls += ' red';
        return '<div class="' + cls + '"><span class="r">' + r + '</span><span class="s1">' + SUIT[s] + '</span><span class="s2">' + SUIT[s] + '</span></div>';
    }
    function kindName(k) { return k === undefined || k === null ? '' : L('hand_' + k); }

    // ---------- the table ----------
    function mine() {
        if (!st.s) return null;
        var seats = st.s.seats || [];
        for (var i = 0; i < seats.length; i++) if (seats[i].seat === st.s.mySeat) return seats[i];
        return null;
    }
    function seatOf(n) {
        var seats = (st.s && st.s.seats) || [];
        for (var i = 0; i < seats.length; i++) if (seats[i].seat === n) return seats[i];
        return null;
    }
    function winners() {
        var out = {};
        var h = st.s && st.s.hand;
        ((h && h.results) || []).forEach(function (r) { out[r.seat] = r; });
        return out;
    }

    function statusOf(e) {
        if (!e) return '';
        if (e.sitOut) return '<span class="mp-sstat">' + esc(L('ui_sitting_out')) + '</span>';
        var h = st.s.hand;
        if (h && e.inHand) {
            if (e.folded) return '<span class="mp-sstat fold">' + esc(L('act_fold')) + '</span>';
            if (e.allIn) return '<span class="mp-sstat allin">' + esc(L('act_allin')) + '</span>';
            if (e.kind !== undefined && h.done) return '<span class="mp-sstat">' + esc(kindName(e.kind)) + '</span>';
            if (e.last) return '<span class="mp-sstat">' + esc(L('act_' + e.last)) + '</span>';
            return '<span class="mp-sstat"></span>';
        }
        if (h) return '<span class="mp-sstat">' + esc(L('ui_wait_next')) + '</span>';
        if (num(e.chips) <= 0) return '<span class="mp-sstat">' + esc(L('ui_no_chips')) + '</span>';
        return '<span class="mp-sstat"></span>';
    }

    function renderSeats() {
        var s = st.s, n = num(s.max) || 6, my = num(s.mySeat) || 1, html = '', win = winners();
        var turn = s.hand && s.hand.turn ? s.hand.turn.seat : null;
        for (var i = 1; i <= n; i++) {
            var r = ((i - my) % n + n) % n;
            var a = (90 + r * 360 / n) * Math.PI / 180;
            var x = 50 + 46 * Math.cos(a), y = 50 + 44 * Math.sin(a);
            var e = seatOf(i);
            var style = 'left:' + x.toFixed(2) + '%;top:' + y.toFixed(2) + '%';
            if (!e) {
                html += '<div class="mp-seat empty" style="' + style + '"><div class="mp-sname">' + esc(L('ui_seat_empty')) + '</div></div>';
                continue;
            }
            var cls = 'mp-seat';
            if (i === my) cls += ' me';
            if (turn === i) cls += ' turn';
            if (e.folded || e.sitOut) cls += ' out';
            if (win[i]) cls += ' win';
            var cards = '';
            if (e.inHand && !e.folded) {
                if (e.cards && e.cards.length) cards = e.cards.map(function (c) { return cardHtml(c, 'sm'); }).join('');
                else cards = cardHtml('back', 'sm') + cardHtml('back', 'sm');
            }
            var bet = num(e.bet) > 0 ? '<div class="mp-sbet ' + (Math.sin(a) > 0.2 ? 'up' : 'down') + ' mc-money">' + money(e.bet) + '</div>' : '';
            html += '<div class="' + cls + '" style="' + style + '">'
                + (cards ? '<div class="mp-scards">' + cards + '</div>' : '')
                + (s.button === i ? '<div class="mp-dealer" title="' + esc(L('ui_dealer')) + '">D</div>' : '')
                + '<div class="mp-sname">' + esc(e.name) + '</div>'
                + '<div class="mp-schips mc-money">' + money(e.chips) + '</div>'
                + statusOf(e)
                + (turn === i ? '<div class="mp-stimer"><i></i></div>' : '')
                + bet + '</div>';
        }
        $('tSeats').innerHTML = html;
    }

    function renderCenter() {
        var s = st.s, h = s.hand;
        $('tName').textContent = s.label || '';
        var pot = 0, board = [];
        if (h) {
            pot = num(h.pot);
            (s.seats || []).forEach(function (e) { pot += num(e.bet); });
            board = h.board || [];
        }
        $('tPot').innerHTML = money(pot);
        var b = '';
        for (var i = 0; i < 5; i++) b += cardHtml(board[i] || null);
        $('tBoard').innerHTML = b;
        var msg = '';
        if (h && h.results && h.results.length) {
            msg = h.results.map(function (r) {
                return r.kind !== undefined && r.kind !== null ? L('ui_wins_with', r.name, plain(r.amount), kindName(r.kind)) : L('ui_wins', r.name, plain(r.amount));
            }).join(' · ');
        } else if (!h) {
            var playing = 0;
            (s.seats || []).forEach(function (e) { if (!e.sitOut && num(e.chips) > 0) playing++; });
            msg = playing < 2 ? L('ui_waiting') : L('ui_next_hand');
        }
        $('tMsg').textContent = msg;
    }

    // what a raise to `to` would be, kept inside the allowed range
    function raiseLimits() {
        var me = st.s && st.s.me;
        if (!me || !me.canRaise) return null;
        return { min: num(me.minTo), max: num(me.maxTo) };
    }
    function setRaise(to) {
        var lim = raiseLimits();
        if (!lim) return;
        st.raiseTo = clamp(Math.round(num(to)), lim.min, lim.max);
        $('rSlider').value = st.raiseTo;
        if (document.activeElement !== $('rAmount')) $('rAmount').value = (st.raiseTo / 100).toFixed(2);
        renderRaiseLabel();
    }
    function renderRaiseLabel() {
        var me = st.s && st.s.me;
        if (!me) { $('aRaise').textContent = L('ui_raise'); return; }
        var lim = raiseLimits();
        var word = me.betting ? L('ui_bet') : L('ui_raise');
        $('aRaise').textContent = lim ? word + ' ' + plain(st.raiseTo) : word;
    }
    function potRaise(frac) {
        var s = st.s, me = s.me;
        if (!me) return 0;
        var bets = 0;
        (s.seats || []).forEach(function (e) { bets += num(e.bet); });
        var afterCall = num(s.hand.pot) + bets + num(me.toCall);
        return num(s.hand.curBet) + Math.floor(afterCall * frac);
    }

    function renderBar() {
        var s = st.s, me = s.me, e = mine(), h = s.hand;
        // my cards and hand
        var cards = '';
        if (e && e.inHand && e.cards) cards = e.cards.map(function (c) { return cardHtml(c, 'lg' + (e.folded ? ' dim' : '')); }).join('');
        else cards = cardHtml(null, 'lg') + cardHtml(null, 'lg');
        $('myCards').innerHTML = cards;
        $('myKind').textContent = e && e.inHand && !e.folded ? kindName(e.kind) : '';
        $('myChips').innerHTML = money(e ? e.chips : 0);
        // actions
        var my = !!me && !st.busy;
        $('aFold').disabled = !my;
        $('aCall').disabled = !my;
        $('aAllin').disabled = !my;
        $('aRaise').disabled = !my || !me.canRaise;
        if (me) $('aCall').textContent = me.canCheck ? L('ui_check') : L('ui_call') + ' ' + plain(me.toCall);
        else $('aCall').textContent = L('ui_check_call');
        var lim = raiseLimits();
        $('raiseRow').classList.toggle('off', !lim);
        if (lim) {
            $('rSlider').min = lim.min; $('rSlider').max = lim.max; $('rSlider').step = 1;
            if (!st.raiseTo || st.raiseTo < lim.min || st.raiseTo > lim.max) st.raiseTo = lim.min;
            setRaise(st.raiseTo);
        } else {
            st.raiseTo = 0;
            renderRaiseLabel();
        }
        // what is going on
        var wait = '';
        if (me) wait = L('ui_your_turn');
        else if (h && h.turn) { var t = seatOf(h.turn.seat); wait = t ? L('ui_waiting_for', t.name) : ''; }
        $('waitMsg').textContent = wait;
        // side buttons
        $('sSitOut').textContent = e && e.sitOut ? L('ui_sit_in') : L('ui_sit_out');
        var inHand = e && e.inHand && h && !h.done;
        $('sAdd').disabled = !!inHand || !e || num(e.chips) >= num(s.maxBuy);
    }

    function render() {
        if (!st.s) return;
        renderCenter();
        renderSeats();
        renderBar();
        tick();
    }

    // ---------- turn timer ----------
    function tick() {
        var on = st.s && st.s.hand && st.s.hand.turn;
        var left = on ? Math.max(0, st.turnEnd - Date.now()) : 0;
        var frac = on ? left / st.turnTotal : 0;
        var cls = frac > 0.5 ? '' : (frac > 0.2 ? 'warn' : 'bad');
        document.querySelectorAll('.mp-stimer i').forEach(function (i) { i.style.width = (frac * 100).toFixed(1) + '%'; i.className = cls; });
        var mineOn = !!(on && st.s.me);
        $('myTimer').classList.toggle('on', mineOn);
        var bar = $('myTimer').firstChild;
        bar.style.width = (mineOn ? frac * 100 : 0).toFixed(1) + '%';
        bar.className = cls;
    }
    setInterval(function () { if (st.seated) tick(); }, 200);

    function setState(s) {
        var oldTurn = st.s && st.s.hand && st.s.hand.turn ? st.s.hand.turn.seat + ':' + st.s.hand.id : null;
        st.s = s;
        var t = s.hand && s.hand.turn;
        if (t) {
            st.turnEnd = Date.now() + num(t.left);
            st.turnTotal = Math.max(1, num(t.total));
        }
        var newTurn = t ? t.seat + ':' + s.hand.id : null;
        if (newTurn !== oldTurn) st.raiseTo = 0;
        render();
    }

    // ---------- acting ----------
    function act(action, amount) {
        if (st.busy || !st.s || !st.s.me) return;
        st.busy = true;
        renderBar();
        post('action', { action: action, amount: amount }).then(function () {
            st.busy = false;
            if (st.s) renderBar();
        });
    }
    function doFold() { if (st.s && st.s.me) act('fold'); }
    function doCall() { if (st.s && st.s.me) act(st.s.me.canCheck ? 'check' : 'call'); }
    function doRaise() {
        var lim = raiseLimits();
        if (!lim) return;
        if (st.raiseTo >= lim.max) act('allin');
        else act('raise', st.raiseTo / 100);
    }
    function doAllin() { if (st.s && st.s.me) act('allin'); }
    function nudge(dir) { if (raiseLimits()) setRaise(st.raiseTo + dir * num(st.s.bb)); }

    $('aFold').onclick = doFold;
    $('aCall').onclick = doCall;
    $('aRaise').onclick = doRaise;
    $('aAllin').onclick = doAllin;
    $('rMin').onclick = function () { var l = raiseLimits(); if (l) setRaise(l.min); };
    $('rHalf').onclick = function () { setRaise(potRaise(0.5)); };
    $('rPot').onclick = function () { setRaise(potRaise(1)); };
    $('rMinus').onclick = function () { nudge(-1); };
    $('rPlus').onclick = function () { nudge(1); };
    $('rSlider').addEventListener('input', function () { setRaise($('rSlider').value); });
    $('rAmount').addEventListener('change', function () { setRaise(toCents($('rAmount').value)); $('rAmount').value = (st.raiseTo / 100).toFixed(2); });

    $('sSitOut').onclick = function () { var e = mine(); post('sitOut', { out: !(e && e.sitOut) }); };
    $('sAdd').onclick = function () {
        var e = mine();
        if (!st.s || !e) return;
        post('addChips').then(function (r) {
            if (r && r.ok) openBuy('add', { label: st.s.label, sb: st.s.sb, bb: st.s.bb, minBuy: st.s.minBuy, maxBuy: st.s.maxBuy, chips: e.chips });
        });
    };
    $('sLeave').onclick = function () { ask(); };

    // ---------- leaving ----------
    function ask() {
        var e = mine(), h = st.s && st.s.hand;
        $('askHand').classList.toggle('mc-hidden', !(e && e.inHand && !e.folded && h && !h.done));
        st.asking = true;
        $('ask').classList.remove('mc-hidden');
    }
    function unask() { st.asking = false; $('ask').classList.add('mc-hidden'); }
    $('askNo').onclick = unask;
    $('askYes').onclick = function () { unask(); post('leave'); };

    // ---------- buy-in / add chips ----------
    function buyLimits() {
        var b = st.buy, i = b.info;
        if (b.mode === 'add') return { min: 1, max: Math.max(0, num(i.maxBuy) - num(i.chips)) };
        return { min: num(i.minBuy), max: Math.min(num(i.maxBuy), num(i.cash)) };
    }
    function buyAmount() { return toCents($('bAmount').value); }
    function renderBuy() {
        var b = st.buy, i = b.info, lim = buyLimits();
        $('bTitle').textContent = i.label || '';
        $('bBlinds').innerHTML = money(i.sb) + ' / ' + money(i.bb);
        $('bRangeLabel').textContent = L(b.mode === 'add' ? 'ui_max_chips' : 'ui_buyin');
        $('bRange').innerHTML = b.mode === 'add' ? money(i.maxBuy) : money(i.minBuy) + ' – ' + money(i.maxBuy);
        $('bCashLine').classList.toggle('mc-hidden', b.mode === 'add');
        $('bChipsLine').classList.toggle('mc-hidden', b.mode !== 'add');
        $('bCash').innerHTML = money(i.cash);
        $('bChips').innerHTML = money(i.chips);
        $('bGo').textContent = L(b.mode === 'add' ? 'ui_add' : 'ui_sit');
        var amt = buyAmount();
        var cant = lim.max < lim.min;
        $('bCant').textContent = b.mode === 'add' ? L('ui_table_max') : L('ui_cant_afford');
        $('bCant').classList.toggle('mc-hidden', !cant);
        $('bGo').disabled = cant || st.busy || amt < lim.min || amt > lim.max;
        $('bSlider').disabled = cant;
    }
    function setBuy(c) {
        var lim = buyLimits();
        c = lim.max >= lim.min ? clamp(Math.round(num(c)), lim.min, lim.max) : lim.min;
        $('bSlider').value = c;
        $('bAmount').value = (c / 100).toFixed(2);
        renderBuy();
    }
    function openBuy(mode, info) {
        st.buy = { mode: mode, info: info };
        var lim = buyLimits();
        $('bSlider').min = lim.min; $('bSlider').max = Math.max(lim.min, lim.max); $('bSlider').step = 1;
        $('buy').classList.remove('mc-hidden');
        setBuy(lim.max);
    }
    function closeBuy(tell) {
        if (!st.buy) return;
        st.buy = null;
        $('buy').classList.add('mc-hidden');
        if (tell) post('cancel');
    }
    function goBuy() {
        if (!st.buy || st.busy || $('bGo').disabled) return;
        st.busy = true;
        renderBuy();
        post('buyin', { amount: buyAmount() / 100 }).then(function (r) {
            st.busy = false;
            if (r && r.ok && st.buy && st.buy.mode === 'add') closeBuy(false);
            else if (st.buy) renderBuy();
        });
    }
    $('bSlider').addEventListener('input', function () { setBuy($('bSlider').value); });
    $('bAmount').addEventListener('input', renderBuy);
    $('bAmount').addEventListener('change', function () { setBuy(buyAmount()); });
    $('bMinus').onclick = function () { setBuy(buyAmount() - (st.buy.mode === 'add' ? num(st.buy.info.bb) : 100)); };
    $('bPlus').onclick = function () { setBuy(buyAmount() + (st.buy.mode === 'add' ? num(st.buy.info.bb) : 100)); };
    $('bCancel').onclick = function () { closeBuy(true); };
    $('bGo').onclick = goBuy;

    // ---------- keys ----------
    document.addEventListener('keydown', function (e) {
        var inInput = e.target.tagName === 'INPUT' && e.target.type !== 'range';
        if (st.buy) {
            if (e.key === 'Escape') { closeBuy(true); e.preventDefault(); }
            else if (e.key === 'Enter') { goBuy(); e.preventDefault(); }
            else if (!inInput && e.key === 'ArrowLeft') { $('bMinus').onclick(); e.preventDefault(); }
            else if (!inInput && e.key === 'ArrowRight') { $('bPlus').onclick(); e.preventDefault(); }
            return;
        }
        if (st.asking) {
            if (e.key === 'Escape') unask();
            else if (e.key === 'Enter') $('askYes').onclick();
            e.preventDefault();
            return;
        }
        if (!st.seated || !st.focused) return;
        if (e.key === 'Escape') { post('unfocus'); e.preventDefault(); return; }
        if (e.key === 'Enter') { if (inInput) setRaise(toCents($('rAmount').value)); doRaise(); e.preventDefault(); return; }
        if (inInput) return;
        var k = e.key.toLowerCase();
        if (k === 'f') doFold();
        else if (k === 'c') doCall();
        else if (k === 'r') doRaise();
        else if (e.key === 'ArrowLeft') { nudge(-1); e.preventDefault(); }
        else if (e.key === 'ArrowRight') { nudge(1); e.preventDefault(); }
    });

    // ---------- messages from Lua ----------
    function setup(d) {
        st.locale = d.locale || st.locale;
        st.lang = d.lang || st.lang;
        st.sign = d.sign !== undefined ? d.sign : st.sign;
        st.focusKey = d.focusKey || st.focusKey;
        applyStatic();
    }
    function focus(on) {
        st.focused = !!on;
        $('keys').classList.toggle('mc-hidden', !st.focused);
        $('hint').classList.toggle('mc-hidden', st.focused || !st.seated);
    }
    function seated() {
        st.seated = true; st.busy = false; st.s = null; st.raiseTo = 0;
        closeBuy(false);
        $('table').classList.remove('mc-hidden');
        $('tSeats').innerHTML = '';
    }
    function close() {
        st.seated = false; st.s = null; st.busy = false;
        closeBuy(false);
        unask();
        $('table').classList.add('mc-hidden');
    }

    window.addEventListener('message', function (e) {
        var d = e.data || {};
        if (d.action === 'setup') setup(d);
        else if (d.action === 'buyin') { st.busy = false; openBuy(d.mode || 'sit', d.info || {}); }
        else if (d.action === 'buyinClose') closeBuy(false);
        else if (d.action === 'seated') seated();
        else if (d.action === 'state') { if (st.seated && d.state) setState(d.state); }
        else if (d.action === 'focus') focus(d.on);
        else if (d.action === 'close') close();
    });

    window.MULTIpoker = { setState: setState, openBuy: openBuy }; // for the preview mock
})();
