/* MULTIbusiness manage screen for owners and staff (GPL v3, part of MULTIcore by RINGO (RINGOscripting)).
   Draws the state the server sent: stock, buy orders, till and ledger, staff,
   the business itself. Every button asks Lua (post 'action'); the server checks
   it and answers with a message and a fresh state. Nothing is changed here. */
(function () {
    'use strict';

    var U = window.MBUI;
    var $ = function (id) { return document.getElementById(id); };
    var L = U.L, esc = U.esc, num = U.num, money = U.money;

    var TABS = [
        { key: 'stock',    label: 'tab_stock',    show: function () { return true; } },
        { key: 'orders',   label: 'tab_orders',   show: function () { return true; } },
        { key: 'till',     label: 'tab_till',     show: function (p) { return p.till; } },
        { key: 'staff',    label: 'tab_staff',    show: function (p) { return p.owner; } },
        { key: 'business', label: 'tab_business', show: function () { return true; } }
    ];

    var m = { s: null, tab: 'stock', busy: false, visible: false, modalFn: null };

    // ---------- small helpers ----------
    function perms() { return (m.s && m.s.perms) || {}; }
    function tabs() { return TABS.filter(function (t) { return t.show(perms()); }); }
    function int(v) { var n = parseInt(v, 10); return isFinite(n) ? n : 0; }
    function dur(sec) {
        sec = Math.max(0, Math.floor(num(sec)));
        var d = Math.floor(sec / 86400), h = Math.floor((sec % 86400) / 3600);
        return L('ui_dur', d, h);
    }
    function when(at) {
        var dt = new Date(num(at) * 1000);
        try { return dt.toLocaleString(U.st.lang, { month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' }); }
        catch (e) { return dt.toLocaleString(); }
    }
    function badge(image) { return '<div class="bz-badge">' + U.imgHtml(image) + '</div>'; }
    function dis(ok) { return ok ? '' : ' disabled'; }
    function section(title, inner) { return '<h3 class="bz-h">' + esc(title) + '</h3>' + inner; }
    function empty(key) { return '<div class="bz-empty">' + esc(L(key)) + '</div>'; }

    // ---------- toasts ----------
    function toast(text, kind) {
        if (!text) return;
        var t = document.createElement('div');
        t.className = 'bz-toast ' + (kind || 'info');
        t.innerHTML = '<small>' + esc(L(kind === 'error' ? 'ui_toast_error' : kind === 'success' ? 'ui_toast_done' : 'title')) + '</small><div>' + esc(text) + '</div>';
        $('toasts').appendChild(t);
        requestAnimationFrame(function () { t.classList.add('in'); });
        setTimeout(function () {
            t.classList.remove('in');
            setTimeout(function () { if (t.parentNode) t.parentNode.removeChild(t); }, 300);
        }, 3800);
    }

    // ---------- modal ----------
    function ask(title, text, fn) {
        m.modalFn = fn;
        $('mModalTitle').textContent = title;
        $('mModalText').textContent = text;
        $('mModal').classList.remove('hidden');
        $('mModalYes').focus();
    }
    function closeModal() { m.modalFn = null; $('mModal').classList.add('hidden'); }
    $('mModalNo').onclick = closeModal;
    $('mModalYes').onclick = function () { var fn = m.modalFn; closeModal(); if (fn) fn(); };

    // ---------- sections ----------
    function stockTab() {
        var p = perms(), s = m.s, html = '';
        var rows = (s.items || []).map(function (it) {
            var desc = esc(L('ui_in_stock', num(it.stock))) + ' &middot; ' + (it.price ? money(it.price) : esc(L('ui_not_listed')));
            if (it.price && s.npc.enabled) desc += ' &middot; <span class="' + (it.npc ? 'ok' : 'off') + '">' + esc(L(it.npc ? 'ui_npc_yes' : 'ui_npc_no')) + '</span>';
            return '<div class="bz-row" data-row="' + esc(it.name) + '">' + badge(it.image)
                + '<div class="bz-main"><div class="bz-name">' + esc(it.label) + '</div><div class="bz-desc">' + desc + '</div></div>'
                + '<div class="bz-ctl">'
                + (p.prices ? '<input class="bz-in sm" data-f="price" type="number" step="0.01" min="0.01" placeholder="' + esc(L('ui_price')) + '" value="' + (it.price ? num(it.price).toFixed(2) : '') + '">'
                    + '<button class="wood-btn" data-act="price" data-enter>' + esc(L('ui_set_price')) + '</button>'
                    + (it.price ? '<button class="wood-btn muted" data-act="unlist">' + esc(L('ui_unlist')) + '</button>' : '') : '')
                + (p.stock && num(it.stock) > 0 ? '<input class="bz-in xs" data-f="take" type="number" min="1" max="' + num(it.stock) + '" value="1">'
                    + '<button class="wood-btn muted" data-act="take">' + esc(L('ui_take')) + '</button>' : '')
                + '</div></div>';
        }).join('');
        html += section(L('ui_in_shop'), rows || empty('ui_no_stock'));
        if (p.stock) {
            var sat = (s.satchel || []).map(function (it) {
                var desc = esc(L('ui_you_have', num(it.amount)));
                if (it.why) desc += ' &middot; <span class="off">' + esc(it.why) + '</span>';
                return '<div class="bz-row' + (it.why ? ' disabled' : '') + '" data-row="' + num(it.slot) + '">' + badge(it.image)
                    + '<div class="bz-main"><div class="bz-name">' + esc(it.label) + '</div><div class="bz-desc">' + desc + '</div></div>'
                    + '<div class="bz-ctl">'
                    + '<input class="bz-in xs" data-f="amount" type="number" min="1" max="' + num(it.amount) + '" value="' + num(it.amount) + '"' + dis(!it.why) + '>'
                    + (p.prices && !it.listed ? '<input class="bz-in sm" data-f="price" type="number" step="0.01" min="0.01" placeholder="' + esc(L('ui_price')) + '"' + dis(!it.why) + '>' : '')
                    + '<button class="wood-btn" data-act="stock" data-enter' + dis(!it.why) + '>' + esc(L('ui_stock_it')) + '</button>'
                    + '</div></div>';
            }).join('');
            html += section(L('ui_from_satchel'), sat || empty('ui_nothing_to_stock'));
            html += '<p class="bz-note">' + esc(L('ui_stock_note')) + '</p>';
        }
        return html;
    }

    function ordersTab() {
        var p = perms(), s = m.s, html = '';
        var rows = (s.orders || []).map(function (o) {
            var desc = esc(L('ui_wanted', num(o.wanted))) + ' &middot; ' + esc(L('ui_pays_each')) + ' ' + money(o.price) + ' &middot; ' + esc(L('ui_in_stock', num(o.stock)));
            return '<div class="bz-row" data-row="' + esc(o.name) + '">' + badge(o.image)
                + '<div class="bz-main"><div class="bz-name">' + esc(o.label) + '</div><div class="bz-desc">' + desc + '</div></div>'
                + '<div class="bz-ctl">' + (p.prices ? '<button class="wood-btn muted" data-act="order_remove">' + esc(L('ui_remove')) + '</button>' : '') + '</div></div>';
        }).join('');
        html += section(L('ui_orders'), rows || empty('ui_no_orders'));
        if (p.prices) {
            var known = {}, opts = '';
            (s.items || []).concat(s.satchel || [], s.orders || []).forEach(function (it) {
                if (!known[it.name]) { known[it.name] = true; opts += '<option value="' + esc(it.name) + '">' + esc(it.label) + '</option>'; }
            });
            html += section(L('ui_new_order'),
                '<div class="bz-row form" data-row="order">'
                + '<div class="bz-ctl wide">'
                + '<input class="bz-in" data-f="item" list="mbItems" placeholder="' + esc(L('ui_item_name')) + '">'
                + '<datalist id="mbItems">' + opts + '</datalist>'
                + '<input class="bz-in sm" data-f="price" type="number" step="0.01" min="0.01" placeholder="' + esc(L('ui_pays_each')) + '">'
                + '<input class="bz-in xs" data-f="wanted" type="number" min="1" max="' + num(s.maxStock) + '" placeholder="' + esc(L('ui_amount')) + '">'
                + '<button class="wood-btn" data-act="order" data-enter>' + esc(L('ui_set_order')) + '</button>'
                + '</div></div>');
        }
        html += '<p class="bz-note">' + esc(L('ui_orders_note')) + '</p>';
        return html;
    }

    function tillTab() {
        var s = m.s, html = '';
        html += '<div class="bz-big"><span>' + esc(L('ui_till')) + '</span><b class="mc-money">' + money(s.till) + '</b></div>';
        html += '<div class="bz-row form" data-row="till"><div class="bz-ctl wide">'
            + '<input class="bz-in" data-f="amount" type="number" step="0.01" min="0.01" placeholder="' + esc(L('ui_amount')) + '">'
            + '<button class="wood-btn" data-act="deposit">' + esc(L('ui_deposit')) + '</button>'
            + '<button class="wood-btn" data-act="withdraw" data-enter>' + esc(L('ui_withdraw')) + '</button>'
            + '</div></div>';
        var rows = (s.ledger || []).map(function (e) {
            var what = esc(L('kind_' + e.kind));
            if (e.label) what += ' &middot; ' + (num(e.amount) > 0 ? num(e.amount) + 'x ' : '') + esc(e.label);
            return '<div class="bz-led"><span class="t">' + esc(when(e.at)) + '</span><span class="w">' + what
                + (e.who ? '<i>' + esc(e.who) + '</i>' : '') + '</span><span class="mc-money">' + (num(e.total) ? money(e.total) : '') + '</span></div>';
        }).join('');
        html += section(L('ui_ledger'), rows || empty('ui_no_ledger'));
        return html;
    }

    function staffTab() {
        var s = m.s, html = '';
        function boxes(st, act) {
            return ['stock', 'prices', 'till'].map(function (k) {
                return '<label class="bz-check"><input type="checkbox" data-f="' + k + '"' + (st[k] ? ' checked' : '') + (act ? ' data-act="' + act + '"' : '') + '><span>' + esc(L('perm_' + k)) + '</span></label>';
            }).join('');
        }
        var rows = (s.staff || []).map(function (st) {
            return '<div class="bz-row" data-row="' + esc(st.cid) + '"><div class="bz-icon">&#9733;</div>'
                + '<div class="bz-main"><div class="bz-name">' + esc(st.name) + '</div><div class="bz-desc">' + boxes(st, 'staff_set') + '</div></div>'
                + '<div class="bz-ctl"><button class="wood-btn muted" data-act="fire">' + esc(L('ui_fire')) + '</button></div></div>';
        }).join('');
        html += section(L('ui_staff') + ' (' + (s.staff || []).length + ' / ' + num(s.maxStaff) + ')', rows || empty('ui_no_staff'));
        html += section(L('ui_hire'),
            '<div class="bz-row form" data-row="hire"><div class="bz-ctl wide">'
            + '<input class="bz-in xs" data-f="id" type="number" min="1" placeholder="' + esc(L('ui_player_id')) + '">'
            + boxes({ stock: true, prices: false, till: false })
            + '<button class="wood-btn" data-act="hire" data-enter>' + esc(L('ui_hire')) + '</button>'
            + '</div></div>');
        html += '<p class="bz-note">' + esc(L('ui_hire_note')) + '</p>';
        return html;
    }

    function businessTab() {
        var p = perms(), s = m.s, u = s.upkeep || {}, html = '';
        if (p.owner) {
            html += section(L('ui_shop_name'),
                '<div class="bz-row form" data-row="name"><div class="bz-ctl wide">'
                + '<input class="bz-in" data-f="name" maxlength="' + num(s.nameMax) + '" placeholder="' + esc(L('ui_name_default')) + '" value="' + esc(s.name) + '">'
                + '<button class="wood-btn" data-act="rename" data-enter>' + esc(L('ui_save')) + '</button>'
                + '</div></div>');
        }
        var up;
        if (!u.enabled) {
            up = '<p class="bz-note">' + esc(L('ui_upkeep_off')) + '</p>';
        } else {
            var left = num(u.left), cls, text;
            if (left <= 0) {
                cls = 'stat-bad';
                text = L('ui_upkeep_overdue', dur(left + num(u.grace)));
            } else {
                cls = left < 2 * 86400 ? 'stat-warn' : 'stat-good';
                text = L('ui_upkeep_paid', dur(left));
            }
            var pct = Math.max(left > 0 ? 4 : 100, Math.min(100, left / Math.max(1, num(u.maxAhead)) * 100));
            up = '<div class="bz-card">'
                + '<div class="bz-line"><span>' + esc(L('ui_upkeep_each', dur(u.period))) + '</span><b class="mc-money">' + money(u.amount) + '</b></div>'
                + '<div class="bz-bar"><div class="fill ' + cls + '" style="width:' + pct.toFixed(1) + '%"></div></div>'
                + '<div class="bz-line small"><span>' + esc(text) + '</span></div>'
                + (u.auto ? '<p class="bz-note">' + esc(L('ui_upkeep_auto')) + '</p>' : '')
                + '<div class="bz-btns" data-row="upkeep">'
                + (p.owner ? '<button class="wood-btn" data-act="pay_cash">' + esc(L('ui_pay_cash')) + '</button>' : '')
                + (p.till ? '<button class="wood-btn" data-act="pay_till">' + esc(L('ui_pay_till')) + '</button>' : '')
                + '</div></div>';
        }
        html += section(L('ui_upkeep'), up);
        if (s.npc && s.npc.enabled) html += '<p class="bz-note">' + esc(L('ui_npc_note', s.npc.cap)) + '</p>';
        if (p.owner) {
            html += section(L('ui_sell_business'),
                '<div class="bz-row form" data-row="transfer"><div class="bz-ctl wide">'
                + '<input class="bz-in xs" data-f="id" type="number" min="1" placeholder="' + esc(L('ui_player_id')) + '">'
                + '<input class="bz-in sm" data-f="price" type="number" step="0.01" min="0" placeholder="' + esc(L('ui_price')) + '">'
                + '<button class="wood-btn" data-act="transfer">' + esc(L('ui_offer')) + '</button>'
                + '</div></div>'
                + '<p class="bz-note">' + esc(L('ui_transfer_note')) + '</p>');
            html += section(L('ui_release'),
                '<div class="bz-card"><div class="bz-line"><span>' + esc(L('ui_release_pays')) + '</span><b class="mc-money">' + money(num(s.sellBack) + num(s.till)) + '</b></div>'
                + '<p class="bz-note">' + esc(L('ui_release_note')) + '</p>'
                + '<div class="bz-btns" data-row="release"><button class="wood-btn danger" data-act="release">' + esc(L('ui_release')) + '</button></div></div>');
        }
        return html;
    }

    var RENDER = { stock: stockTab, orders: ordersTab, till: tillTab, staff: staffTab, business: businessTab };

    // ---------- drawing ----------
    function snapshot() {
        var keep = {}, focus = null;
        $('mBody').querySelectorAll('[data-row] [data-f]').forEach(function (el) {
            var k = el.closest('[data-row]').getAttribute('data-row') + '|' + el.getAttribute('data-f');
            if (el.type !== 'checkbox') keep[k] = el.value;
            if (el === document.activeElement) focus = k;
        });
        return { keep: keep, focus: focus, scroll: $('mBody').scrollTop };
    }
    function restore(snap) {
        $('mBody').querySelectorAll('[data-row] [data-f]').forEach(function (el) {
            var k = el.closest('[data-row]').getAttribute('data-row') + '|' + el.getAttribute('data-f');
            if (snap.keep[k] !== undefined && el.type !== 'checkbox') el.value = snap.keep[k];
            if (snap.focus === k) el.focus();
        });
        $('mBody').scrollTop = snap.scroll;
    }

    function render(keepInputs) {
        var s = m.s;
        if (!s) return;
        var list = tabs();
        if (!list.some(function (t) { return t.key === m.tab; })) m.tab = list[0].key;
        var snap = keepInputs ? snapshot() : null;
        $('mTitle').textContent = s.label || '';
        $('mSub').textContent = (s.town || '') + ' · ' + L(perms().owner ? 'ui_owner' : 'ui_employee');
        $('mTill').innerHTML = money(s.till);
        $('mCash').innerHTML = money(s.cash);
        $('mLines').textContent = num(s.lines) + ' / ' + num(s.maxLines);
        $('mTabs').innerHTML = list.map(function (t) {
            return '<button class="bz-tab' + (t.key === m.tab ? ' active' : '') + '" data-tab="' + t.key + '">' + esc(L(t.label)) + '</button>';
        }).join('');
        $('mBody').innerHTML = RENDER[m.tab]();
        U.wireImages($('mBody'));
        if (snap) restore(snap);
        else $('mBody').scrollTop = 0;
        $('mBody').classList.toggle('busy', m.busy);
    }

    // ---------- talking to Lua ----------
    function act(action, data) {
        if (m.busy) return;
        m.busy = true;
        $('mBody').classList.add('busy');
        U.post('action', { action: action, data: data || {} }).then(function (r) {
            m.busy = false;
            r = r || {};
            if (r.msg) toast(r.msg, r.ok ? 'success' : 'error');
            if (r.mode === 'manage' && r.state) { m.s = r.state; render(!r.ok); }
            else if (r.mode === 'shop' && r.state) U.backToStore(r.state);
            else render(true);
        });
    }

    function back() {
        if (m.busy) return;
        m.busy = true;
        U.post('mode', { manage: false }).then(function (r) {
            m.busy = false;
            if (r && r.mode === 'shop' && r.state) U.backToStore(r.state);
            else U.close(true);
        });
    }

    function rowOf(el) {
        var row = el.closest('[data-row]'), f = {};
        row.querySelectorAll('[data-f]').forEach(function (i) { f[i.getAttribute('data-f')] = i.type === 'checkbox' ? i.checked : i.value; });
        return { key: row.getAttribute('data-row'), f: f };
    }

    function run(a, el) {
        var r = rowOf(el), s = m.s;
        if (a === 'price') act('price_set', { name: r.key, price: r.f.price });
        else if (a === 'unlist') act('price_set', { name: r.key, price: '' });
        else if (a === 'take') act('stock_take', { name: r.key, amount: int(r.f.take) });
        else if (a === 'stock') act('stock_add', { slot: int(r.key), amount: int(r.f.amount), price: r.f.price || '' });
        else if (a === 'order') act('order_set', { name: r.f.item, price: r.f.price, wanted: int(r.f.wanted) });
        else if (a === 'order_remove') act('order_remove', { name: r.key });
        else if (a === 'deposit') act('till_deposit', { amount: r.f.amount });
        else if (a === 'withdraw') act('till_withdraw', { amount: r.f.amount });
        else if (a === 'staff_set') act('staff_set', { cid: r.key, stock: r.f.stock, prices: r.f.prices, till: r.f.till });
        else if (a === 'hire') act('staff_hire', { id: int(r.f.id), stock: r.f.stock, prices: r.f.prices, till: r.f.till });
        else if (a === 'rename') act('rename', { name: r.f.name });
        else if (a === 'pay_cash') act('upkeep_pay', { from: 'cash' });
        else if (a === 'pay_till') act('upkeep_pay', { from: 'till' });
        else if (a === 'fire') {
            var who = (s.staff || []).filter(function (x) { return x.cid === r.key; })[0];
            ask(L('ui_fire'), L('ui_fire_confirm', who ? who.name : ''), function () { act('staff_fire', { cid: r.key }); });
        } else if (a === 'transfer') {
            ask(L('ui_sell_business'), L('ui_transfer_confirm', int(r.f.id), U.st.sign + num(r.f.price).toFixed(2)), function () {
                act('transfer', { id: int(r.f.id), price: num(r.f.price) });
            });
        } else if (a === 'release') {
            ask(L('ui_release'), L('ui_release_confirm', U.st.sign + (num(s.sellBack) + num(s.till)).toFixed(2)), function () { act('release', {}); });
        }
    }

    // ---------- input ----------
    $('mTabs').addEventListener('click', function (e) {
        var b = e.target.closest('[data-tab]');
        if (b && b.getAttribute('data-tab') !== m.tab) { m.tab = b.getAttribute('data-tab'); render(false); }
    });
    $('mBody').addEventListener('click', function (e) {
        var b = e.target.closest('button[data-act]');
        if (b && !b.disabled && !m.busy) run(b.getAttribute('data-act'), b);
    });
    $('mBody').addEventListener('change', function (e) {
        var c = e.target;
        if (c.type === 'checkbox' && c.getAttribute('data-act') && !m.busy) run(c.getAttribute('data-act'), c);
    });
    $('mBack').onclick = back;
    $('mClose').onclick = function () { U.close(true); };

    document.addEventListener('keydown', function (e) {
        if (!m.visible) return;
        if (e.key === 'Escape') {
            if (m.modalFn) closeModal(); else back();
            e.preventDefault();
            return;
        }
        if (m.modalFn) {
            if (e.key === 'Enter') { $('mModalYes').click(); e.preventDefault(); }
            return;
        }
        if (e.key === 'Enter' && e.target.tagName === 'INPUT') {
            var row = e.target.closest('[data-row]');
            var b = row && row.querySelector('[data-enter]');
            if (b && !b.disabled) b.click();
            e.preventDefault();
            return;
        }
        if (e.key === 'Tab' && e.target.tagName !== 'INPUT') {
            var list = tabs(), i = list.map(function (t) { return t.key; }).indexOf(m.tab);
            m.tab = list[(i + (e.shiftKey ? list.length - 1 : 1)) % list.length].key;
            render(false);
            e.preventDefault();
        }
    });

    // ---------- called by app.js ----------
    window.MBManage = {
        show: function (state) {
            var again = m.visible && m.s && m.s.id === state.id;
            m.s = state;
            if (!again) { m.tab = 'stock'; closeModal(); }
            m.visible = true;
            $('manage').classList.remove('hidden');
            render(again);
        },
        hide: function () {
            m.visible = false;
            m.busy = false;
            closeModal();
            $('manage').classList.add('hidden');
        },
        toast: toast
    };
})();
