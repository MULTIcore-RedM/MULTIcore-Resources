/* MULTIlottery page. Based on phils-lottery by Phil (from Markus Mueller's VORP lottery). Part of MULTIcore (GPL v3).
   Every word on screen comes from the locales (sent by Lua with each open). */
(function () {
    'use strict';

    var RESOURCE = typeof window.GetParentResourceName === 'function' ? window.GetParentResourceName() : 'MULTIlottery';
    var PLAIN_FONT = /^(ru|uk|bg|el|zh|ja|ko|ar|th|vi)$/;
    var T = {};

    function post(name, data) {
        return fetch('https://' + RESOURCE + '/' + name, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data || {})
        }).catch(function () {});
    }

    function $(id) { return document.getElementById(id); }

    // one line of text; %s markers are filled in order
    function t(key) {
        var text = T[key] != null ? String(T[key]) : key;
        for (var i = 1; i < arguments.length; i++) {
            var value = String(arguments[i]);
            text = text.replace('%s', function () { return value; });
        }
        return text;
    }

    var ui = $('ui');
    var confirmBox = $('confirm');
    var ticketOverlay = $('ticket-overlay');
    var payoutOverlay = $('payout-overlay');

    function applyText(data) {
        if (data && data.text) T = data.text;
        document.querySelectorAll('[data-t]').forEach(function (el) { el.textContent = t(el.getAttribute('data-t')); });
        if (data && data.lang) {
            var plain = PLAIN_FONT.test(data.lang);
            [ui, ticketOverlay, payoutOverlay].forEach(function (el) { el.classList.toggle('mc-cyrillic', plain); });
        }
    }

    function money(amount) {
        var n = Math.max(0, Math.floor(Number(amount) || 0));
        return '$' + String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    function pad(value, length) {
        var text = String(value);
        while (text.length < length) text = '0' + text;
        return text;
    }

    function formatTime(seconds) {
        var minutes = Math.floor((Number(seconds) || 0) / 60);
        if (minutes < 1) return t('time_less_minute');
        if (minutes === 1) return t('time_minute');
        if (minutes >= 60) return t('time_hours', Math.floor(minutes / 60), minutes % 60);
        return t('time_minutes', minutes);
    }

    // ------------------------------------------------------------
    // the menu
    // ------------------------------------------------------------
    var status = {};
    var drawAt = 0;          // when the draw is due (ms, page clock)
    var countdown = null;
    var buyLocked = false;

    function renderTime() {
        var left = Math.max(0, Math.round((drawAt - Date.now()) / 1000));
        $('time-left').textContent = (status.drawing || left <= 0) ? t('drawing_now') : t('next_draw', formatTime(left));
    }

    function renderWinners(history) {
        var list = $('winners');
        list.innerHTML = '';
        if (!Array.isArray(history) || !history.length) {
            var empty = document.createElement('div');
            empty.className = 'lt-empty';
            empty.textContent = t('no_winners');
            list.appendChild(empty);
            return;
        }
        history.forEach(function (w) {
            var row = document.createElement('div');
            row.className = 'mc-row lt-winner';
            var main = document.createElement('div');
            main.className = 'lt-winner-main';
            var name = document.createElement('span');
            name.className = 'lt-winner-name';
            name.textContent = w.name || '';
            var date = document.createElement('span');
            date.className = 'mc-sub';
            date.textContent = w.date || '';
            main.appendChild(name);
            main.appendChild(date);
            var amount = document.createElement('span');
            amount.className = 'lt-winner-amount';
            amount.textContent = money(w.amount);
            row.appendChild(main);
            row.appendChild(amount);
            list.appendChild(row);
        });
    }

    function renderStatus(s) {
        if (!s) return;
        status = s;
        drawAt = Date.now() + (Number(s.timeLeft) || 0) * 1000;

        var total = Number(s.totalTickets) || 0;
        var yours = Number(s.yourTickets) || 0;
        var max = Number(s.maxTickets) || 0;
        var winnings = Number(s.winnings) || 0;

        $('jackpot').textContent = money(s.jackpot);
        $('stat-players').textContent = Number(s.totalPlayers) || 0;
        $('stat-sold').textContent = total;
        $('stat-yours').textContent = yours;
        $('buy-price').textContent = money(s.price);
        $('confirm-cost').textContent = t('confirm_cost', money(s.price).slice(1));
        $('limit-note').textContent = max > 0 ? t('limit', max) : t('no_limit');

        var share = total > 0 ? Math.min(100, yours / total * 100) : 0;
        $('share-pct').textContent = share.toFixed(1) + '%';
        $('share-fill').style.width = share + '%';

        var banner = $('winnings-banner');
        banner.classList.toggle('mc-hidden', winnings <= 0);
        banner.textContent = winnings > 0 ? t('winnings_waiting', money(winnings).slice(1)) : '';
        $('btn-claim').classList.toggle('primary', winnings > 0);
        $('btn-buy').classList.toggle('primary', winnings <= 0);
        $('btn-buy').disabled = !!s.drawing || (max > 0 && yours >= max);

        renderWinners(s.history);
        renderTime();
    }

    function openMenu(data) {
        applyText(data);
        confirmBox.classList.add('mc-hidden');
        renderStatus(data.status);
        ui.classList.remove('mc-hidden');
        if (countdown) window.clearInterval(countdown);
        countdown = window.setInterval(renderTime, 1000);
    }

    function hideMenu() {
        ui.classList.add('mc-hidden');
        confirmBox.classList.add('mc-hidden');
        if (countdown) { window.clearInterval(countdown); countdown = null; }
    }

    function closeMenu() {
        hideMenu();
        post('close');
    }

    $('btn-close').addEventListener('click', closeMenu);
    $('btn-claim').addEventListener('click', function () { post('claim'); });
    $('btn-buy').addEventListener('click', function () {
        if (buyLocked || $('btn-buy').disabled) return;
        confirmBox.classList.remove('mc-hidden');
    });
    $('confirm-no').addEventListener('click', function () { confirmBox.classList.add('mc-hidden'); });
    $('confirm-yes').addEventListener('click', function () {
        if (buyLocked) return;
        buyLocked = true;
        confirmBox.classList.add('mc-hidden');
        post('buy');
        window.setTimeout(function () { buyLocked = false; }, 1000);
    });

    // Esc closes the confirmation first, then the menu
    document.addEventListener('keydown', function (e) {
        if (e.key !== 'Escape' || ui.classList.contains('mc-hidden')) return;
        e.preventDefault();
        if (!confirmBox.classList.contains('mc-hidden')) {
            confirmBox.classList.add('mc-hidden');
            return;
        }
        closeMenu();
    });

    // ------------------------------------------------------------
    // sounds (made on the fly, no audio files)
    // ------------------------------------------------------------
    var audio = null;

    function audioCtx() {
        var Ctor = window.AudioContext || window.webkitAudioContext;
        if (!Ctor) return null;
        if (!audio) audio = new Ctor();
        if (audio.state === 'suspended') audio.resume();
        return audio;
    }

    function tone(type, from, to, peak, time, length) {
        var osc = audio.createOscillator();
        var gain = audio.createGain();
        osc.type = type;
        osc.frequency.setValueAtTime(from, time);
        if (to !== from) osc.frequency.exponentialRampToValueAtTime(to, time + length * 0.7);
        gain.gain.setValueAtTime(0.0001, time);
        gain.gain.exponentialRampToValueAtTime(peak, time + 0.015);
        gain.gain.exponentialRampToValueAtTime(0.0001, time + length);
        osc.connect(gain);
        gain.connect(audio.destination);
        osc.start(time);
        osc.stop(time + length + 0.05);
    }

    function thud(time) { tone('sine', 120, 50, 0.16, time, 0.35); }
    function coin(freq, time) { tone('triangle', freq, freq, 0.07, time, 0.5); }

    function playPayoutSound() {
        try {
            if (!audioCtx()) return;
            var now = audio.currentTime + 0.05;
            thud(now + 0.9);
            [1568, 2093, 2637, 3136].forEach(function (f, i) { coin(f, now + 1.62 + i * 0.06); });
        } catch (err) { /* sound is optional */ }
    }

    function playTicketSound() {
        try {
            if (!audioCtx()) return;
            var now = audio.currentTime + 0.05;
            tone('triangle', 900, 260, 0.05, now + 0.1, 0.2);
            thud(now + 1.05);
            coin(2093, now + 1.22);
        } catch (err) { /* sound is optional */ }
    }

    // ------------------------------------------------------------
    // payout animation
    // ------------------------------------------------------------
    var payoutHide = null, payoutReset = null, payoutCount = null, payoutRaf = null;

    (function buildDust() {
        var box = $('payout-dust');
        for (var i = 0; i < 36; i++) {
            var dust = document.createElement('span');
            var size = 2 + Math.random() * 3;
            var duration = 6 + Math.random() * 8;
            dust.className = 'dust';
            dust.style.left = (Math.random() * 100) + '%';
            dust.style.width = size + 'px';
            dust.style.height = size + 'px';
            dust.style.animationDuration = duration + 's';
            dust.style.animationDelay = (-Math.random() * duration) + 's';
            dust.style.setProperty('--drift', (Math.random() * 140 - 70) + 'px');
            box.appendChild(dust);
        }
    })();

    function buildCoins() {
        var field = $('coin-field');
        field.innerHTML = '';
        var count = 34;
        for (var i = 0; i < count; i++) {
            var angle = (Math.PI * 2 * i) / count + Math.random() * 0.6;
            var distance = 70 + Math.random() * 160;
            var bill = Math.random() > 0.78;
            var c = document.createElement('span');
            c.className = bill ? 'coin bill' : 'coin';
            if (!bill) {
                var size = 10 + Math.random() * 8;
                c.style.width = size + 'px';
                c.style.height = size + 'px';
                c.style.margin = (-size / 2) + 'px 0 0 ' + (-size / 2) + 'px';
            }
            c.style.setProperty('--tx', (Math.cos(angle) * distance).toFixed(1) + 'px');
            c.style.setProperty('--ty', (Math.sin(angle) * distance * 0.85 + 70).toFixed(1) + 'px');
            c.style.setProperty('--delay', (1.6 + Math.random() * 0.3).toFixed(2) + 's');
            c.style.setProperty('--spin', Math.round(Math.random() * 720 - 360) + 'deg');
            field.appendChild(c);
        }
    }

    function countUp(target, duration) {
        var start = performance.now();
        function step(now) {
            var p = Math.min(1, (now - start) / duration);
            var eased = 1 - Math.pow(1 - p, 3);
            $('payout-amount').textContent = money(Math.round(target * eased));
            if (p < 1) payoutRaf = window.requestAnimationFrame(step);
            else { payoutRaf = null; $('payout-amount').textContent = money(target); }
        }
        payoutRaf = window.requestAnimationFrame(step);
    }

    function stopPayoutTimers() {
        window.clearTimeout(payoutHide);
        window.clearTimeout(payoutCount);
        window.clearTimeout(payoutReset);
        if (payoutRaf) { window.cancelAnimationFrame(payoutRaf); payoutRaf = null; }
    }

    function showPayout(data) {
        applyText(data);
        var amount = Number(data.amount) || 0;
        var duration = Math.max(2500, Number(data.duration) || 8000);
        stopPayoutTimers();
        if (ticketOverlay.classList.contains('play')) hideTicket();

        payoutOverlay.classList.remove('play', 'closing');
        void payoutOverlay.offsetWidth; // restart the CSS animations
        $('payout-amount').textContent = money(0);
        buildCoins();
        payoutOverlay.classList.add('play');
        if (data.sound !== false) playPayoutSound();

        // the bag lands and bursts before the amount counts up
        payoutCount = window.setTimeout(function () { countUp(amount, 1400); }, 1950);
        payoutHide = window.setTimeout(hidePayout, duration);
    }

    function hidePayout() {
        stopPayoutTimers();
        if (!payoutOverlay.classList.contains('play')) return;
        payoutOverlay.classList.add('closing');
        payoutReset = window.setTimeout(function () { payoutOverlay.classList.remove('play', 'closing'); }, 750);
    }

    // ------------------------------------------------------------
    // ticket animation
    // ------------------------------------------------------------
    var ticketHide = null, ticketReset = null;

    function showTicket(data) {
        applyText(data);
        var ticket = data.ticket || {};
        var count = Number(ticket.ticketCount) || 0;
        var duration = Math.max(2000, Number(data.duration) || 4500);
        window.clearTimeout(ticketHide);
        window.clearTimeout(ticketReset);
        if (payoutOverlay.classList.contains('play')) hidePayout();

        ticketOverlay.classList.remove('play', 'closing');
        void ticketOverlay.offsetWidth; // restart the CSS animations

        $('ticket-price').textContent = money(ticket.ticketPrice);
        $('ticket-serial').textContent = t('ticket_serial', pad(count, 6));
        $('ticket-stub').textContent = count > 0 ? pad(count, 2) : '--';

        var parts = [];
        if (count > 0) parts.push(t('ticket_number', count));
        if (ticket.timeLeft != null) parts.push(t('next_draw', formatTime(ticket.timeLeft)));
        parts.push(t('good_luck'));
        $('ticket-caption').textContent = parts.join(' · ');

        ticketOverlay.classList.add('play');
        if (data.sound !== false) playTicketSound();
        ticketHide = window.setTimeout(hideTicket, duration);
    }

    function hideTicket() {
        window.clearTimeout(ticketHide);
        if (!ticketOverlay.classList.contains('play')) return;
        ticketOverlay.classList.add('closing');
        ticketReset = window.setTimeout(function () { ticketOverlay.classList.remove('play', 'closing'); }, 600);
    }

    // ------------------------------------------------------------
    // messages from Lua
    // ------------------------------------------------------------
    window.addEventListener('message', function (event) {
        var data = event.data || {};
        switch (data.action) {
            case 'open': openMenu(data); break;
            case 'status': renderStatus(data.status); break;
            case 'close': hideMenu(); break;
            case 'showTicket': showTicket(data); break;
            case 'hideTicket': hideTicket(); break;
            case 'showPayout': showPayout(data); break;
            case 'hidePayout': hidePayout(); break;
        }
    });
})();
