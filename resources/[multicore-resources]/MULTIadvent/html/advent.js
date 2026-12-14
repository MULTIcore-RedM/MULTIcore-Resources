/* MULTIadvent page: the calendar board and the door reveal.
   Based on phils-advent by Phil (board, reveal animation and the synthesised sound).
   Part of MULTIcore (GPL v3). All words come from the locales (sent as "text"). */
(function () {
    'use strict';

    var RESOURCE = typeof window.GetParentResourceName === 'function' ? window.GetParentResourceName() : 'MULTIadvent';
    var PLAIN_FONT = /^(ru|uk|bg|el|zh|ja|ko|ar|th|vi)$/;
    var T = {};

    function $(id) { return document.getElementById(id); }

    // one line of text; %s markers are filled in order
    function t(key) {
        var text = T[key] != null ? String(T[key]) : key;
        for (var i = 1; i < arguments.length; i++) text = text.replace('%s', String(arguments[i]));
        return text;
    }

    function applyText(data) {
        if (data && data.text) T = data.text;
        document.querySelectorAll('[data-t]').forEach(function (el) { el.textContent = t(el.getAttribute('data-t')); });
        if (data && data.lang) {
            var plain = PLAIN_FONT.test(data.lang);
            menuEl.classList.toggle('mc-cyrillic', plain);
            app.classList.toggle('mc-cyrillic', plain);
        }
    }

    function post(name, payload) {
        fetch('https://' + RESOURCE + '/' + name, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(payload || {})
        }).catch(function () { /* NUI callbacks are best-effort */ });
    }

    var app = $('adventApp');
    var snowEl = $('snow');
    var bokehEl = $('bokeh');
    var bulbsEl = $('bulbs');
    var sparkField = $('sparkField');
    var doorDayEl = $('doorDay');
    var headerDayEl = $('headerDay');
    var captionKickerEl = $('captionKicker');
    var captionAmountEl = $('captionAmount');
    var captionLabelEl = $('captionLabel');
    var captionSubEl = $('captionSub');

    var menuEl = $('calendarMenu');
    var menuSnowEl = $('menuSnow');
    var menuDaysEl = $('menuDays');
    var menuBulbsEl = $('menuBulbs');
    var menuProgressCountEl = $('menuProgressCount');
    var menuBarFillEl = $('menuBarFill');
    var menuHintEl = $('menuHint');
    var menuCloseEl = $('menuClose');

    var hideTimer = null;
    var resetTimer = null;
    var countTimer = null;
    var countRaf = null;
    var audioCtx = null;

    var menuOpen = false;
    var menuPending = false;
    var menuState = { today: 0, opened: {}, preview: false };
    var menuHideTimer = null;
    var menuFallbackTimer = null;

    /* -------------------------------------------------------------- */
    /*  Snow and floating lights                                      */
    /* -------------------------------------------------------------- */
    function buildSnow(container, count) {
        for (var i = 0; i < count; i++) {
            var flake = document.createElement('span');
            var size = 2 + Math.random() * 3;
            var duration = 8 + Math.random() * 9;

            flake.className = 'flake';
            flake.style.left = (Math.random() * 100) + '%';
            flake.style.width = size + 'px';
            flake.style.height = size + 'px';
            flake.style.opacity = (0.3 + Math.random() * 0.4).toFixed(2);
            flake.style.animationDuration = duration + 's';
            flake.style.animationDelay = (-Math.random() * duration) + 's';
            flake.style.setProperty('--drift', (Math.random() * 170 - 85) + 'px');

            container.appendChild(flake);
        }
    }

    function buildBokeh() {
        for (var i = 0; i < 12; i++) {
            var dot = document.createElement('span');
            var size = 6 + Math.random() * 12;
            var duration = 6 + Math.random() * 8;

            dot.className = 'bokeh-dot';
            dot.style.left = (Math.random() * 100) + '%';
            dot.style.top = (25 + Math.random() * 70) + '%';
            dot.style.width = size + 'px';
            dot.style.height = size + 'px';
            dot.style.animationDuration = duration + 's';
            dot.style.animationDelay = (-Math.random() * duration) + 's';

            bokehEl.appendChild(dot);
        }
    }

    /* -------------------------------------------------------------- */
    /*  Fairy lights round the frame                                  */
    /* -------------------------------------------------------------- */
    function buildBulbs() {
        var width = 300;
        var height = 360;
        var total = 28;
        var perimeter = 2 * (width + height);
        var colors = ['', 'red', 'green'];

        for (var i = 0; i < total; i++) {
            var distance = (i / total) * perimeter;
            var x = 0;
            var y = 0;

            if (distance < width) {
                x = distance;
            } else if ((distance -= width) < height) {
                x = width;
                y = distance;
            } else if ((distance -= height) < width) {
                x = width - distance;
                y = height;
            } else {
                distance -= width;
                y = height - distance;
            }

            var bulb = document.createElement('span');
            bulb.className = 'bulb ' + colors[i % colors.length];
            bulb.style.left = x + 'px';
            bulb.style.top = y + 'px';
            bulb.style.setProperty('--delay', (0.55 + i * 0.035).toFixed(2) + 's');

            bulbsEl.appendChild(bulb);
        }
    }

    /* -------------------------------------------------------------- */
    /*  Sparkle burst                                                 */
    /* -------------------------------------------------------------- */
    function buildSparkles() {
        sparkField.innerHTML = '';

        var count = 40;
        var palette = ['', 'red', 'green'];

        for (var i = 0; i < count; i++) {
            var spark = document.createElement('span');
            var angle = (Math.PI * 2 * i) / count + Math.random() * 0.5;
            var distance = 90 + Math.random() * 170;
            var color = palette[i % palette.length];

            spark.className = 'spark ' + color + (Math.random() > 0.55 ? ' square' : '');
            spark.style.setProperty('--tx', (Math.cos(angle) * distance).toFixed(1) + 'px');
            spark.style.setProperty('--ty', (Math.sin(angle) * distance * 0.9 + 30).toFixed(1) + 'px');
            spark.style.setProperty('--delay', (1.85 + Math.random() * 0.35).toFixed(2) + 's');

            var size = (4 + Math.random() * 5).toFixed(1);
            spark.style.width = size + 'px';
            spark.style.height = size + 'px';

            sparkField.appendChild(spark);
        }
    }

    /* -------------------------------------------------------------- */
    /*  Formatting                                                    */
    /* -------------------------------------------------------------- */
    function formatMoney(amount) {
        return Math.round(amount).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    function pad(value, length) {
        var text = String(value);
        while (text.length < length) text = '0' + text;
        return text;
    }

    /* -------------------------------------------------------------- */
    /*  Sound: door whoosh, sleigh bells and a Jingle Bells motif     */
    /*  (made here with WebAudio, no sound file)                      */
    /* -------------------------------------------------------------- */
    function audio() {
        var AudioCtor = window.AudioContext || window.webkitAudioContext;
        if (!AudioCtor) return null;
        if (!audioCtx) audioCtx = new AudioCtor();
        if (audioCtx.state === 'suspended') audioCtx.resume();
        return audioCtx;
    }

    function bell(freq, time, volume, duration) {
        var osc = audioCtx.createOscillator();
        var harmonic = audioCtx.createOscillator();
        var gain = audioCtx.createGain();

        osc.type = 'sine';
        osc.frequency.value = freq;
        harmonic.type = 'sine';
        harmonic.frequency.value = freq * 2.005;

        gain.gain.setValueAtTime(0.0001, time);
        gain.gain.exponentialRampToValueAtTime(volume, time + 0.012);
        gain.gain.exponentialRampToValueAtTime(0.0001, time + duration);

        osc.connect(gain);
        harmonic.connect(gain);
        gain.connect(audioCtx.destination);

        osc.start(time);
        harmonic.start(time);
        osc.stop(time + duration + 0.05);
        harmonic.stop(time + duration + 0.05);
    }

    function whoosh(time, duration, volume, freqStart, freqEnd) {
        var sampleRate = audioCtx.sampleRate;
        var frames = Math.floor(sampleRate * duration);
        var buffer = audioCtx.createBuffer(1, frames, sampleRate);
        var data = buffer.getChannelData(0);

        for (var i = 0; i < frames; i++) data[i] = Math.random() * 2 - 1;

        var source = audioCtx.createBufferSource();
        var filter = audioCtx.createBiquadFilter();
        var gain = audioCtx.createGain();

        source.buffer = buffer;
        filter.type = 'bandpass';
        filter.Q.value = 0.9;
        filter.frequency.setValueAtTime(freqStart, time);
        filter.frequency.exponentialRampToValueAtTime(freqEnd, time + duration);

        gain.gain.setValueAtTime(0.0001, time);
        gain.gain.exponentialRampToValueAtTime(volume, time + duration * 0.35);
        gain.gain.exponentialRampToValueAtTime(0.0001, time + duration);

        source.connect(filter);
        filter.connect(gain);
        gain.connect(audioCtx.destination);

        source.start(time);
        source.stop(time + duration + 0.05);
    }

    function playAdventSound() {
        try {
            if (!audio()) return;
            var now = audioCtx.currentTime + 0.05;

            whoosh(now + 1.62, 1.1, 0.055, 260, 1600);         // the door swings open

            bell(2637, now + 1.9, 0.045, 0.35);                 // sleigh bell shimmer
            bell(3136, now + 1.98, 0.035, 0.35);
            bell(3520, now + 2.06, 0.03, 0.35);

            var melody = [                                      // Jingle Bells
                [659.25, 0.00], [659.25, 0.18], [659.25, 0.36],
                [659.25, 0.66], [659.25, 0.84], [659.25, 1.02],
                [659.25, 1.32], [783.99, 1.50], [523.25, 1.68],
                [587.33, 1.84], [659.25, 2.00]
            ];
            melody.forEach(function (note) { bell(note[0], now + 2.05 + note[1], 0.075, 0.75); });
        } catch (err) { /* sound is optional */ }
    }

    function playMenuSound() {
        try {
            if (!audio()) return;
            var now = audioCtx.currentTime + 0.02;
            bell(1318.5, now, 0.05, 0.35);
            bell(1760, now + 0.07, 0.04, 0.5);
            whoosh(now, 0.4, 0.028, 320, 1300);
        } catch (err) { /* sound is optional */ }
    }

    /* -------------------------------------------------------------- */
    /*  The reveal                                                    */
    /* -------------------------------------------------------------- */
    function showAdvent(data) {
        var reward = data.reward || {};
        var day = Number(data.day) || 0;
        var duration = Math.max(3000, Number(data.duration) || 9000);

        applyText(data);
        if (menuOpen) hideCalendar();

        clearTimeout(hideTimer);
        clearTimeout(resetTimer);
        clearTimeout(countTimer);
        if (countRaf) { cancelAnimationFrame(countRaf); countRaf = null; }

        app.classList.remove('play', 'closing');
        void app.offsetWidth; // restart the CSS animations

        doorDayEl.textContent = day > 0 ? pad(day, 2) : '??';
        headerDayEl.textContent = day > 0 ? t('header_day', day) : t('gift');
        captionKickerEl.textContent = day > 0 ? t('unlocked', day) : t('gift_for_you');

        if (reward.type === 'money') {
            var target = Number(reward.amount) || 0;
            captionAmountEl.textContent = '$0';
            captionLabelEl.textContent = reward.label || t('cash_label');
            captionSubEl.textContent = t('added_cash');
            countTimer = setTimeout(function () { countUp(target, 1100); }, 2550);
        } else {
            captionAmountEl.textContent = (Number(reward.count) || 1) + 'x';
            captionLabelEl.textContent = reward.label || reward.name || t('gift');
            captionSubEl.textContent = t('added_satchel');
        }

        buildSparkles();
        app.classList.add('play');

        if (data.sound !== false) playAdventSound();

        hideTimer = setTimeout(hideAdvent, duration);
    }

    function countUp(target, duration) {
        var start = performance.now();

        function step(now) {
            var p = Math.min(1, (now - start) / duration);
            var eased = 1 - Math.pow(1 - p, 3);
            captionAmountEl.textContent = '$' + formatMoney(target * eased);
            if (p < 1) {
                countRaf = requestAnimationFrame(step);
            } else {
                countRaf = null;
                captionAmountEl.textContent = '$' + formatMoney(target);
            }
        }

        countRaf = requestAnimationFrame(step);
    }

    function hideAdvent() {
        clearTimeout(hideTimer);
        clearTimeout(countTimer);
        if (countRaf) { cancelAnimationFrame(countRaf); countRaf = null; }
        if (!app.classList.contains('play')) return;

        app.classList.add('closing');
        resetTimer = setTimeout(function () { app.classList.remove('play', 'closing'); }, 850);
    }

    /* -------------------------------------------------------------- */
    /*  The board                                                     */
    /* -------------------------------------------------------------- */
    function buildMenuBulbs() {
        var colors = ['', 'red', 'green'];
        for (var i = 0; i < 22; i++) {
            var bulb = document.createElement('span');
            bulb.className = 'menu-bulb ' + colors[i % colors.length];
            bulb.style.setProperty('--delay', (i * 0.11).toFixed(2) + 's');
            menuBulbsEl.appendChild(bulb);
        }
    }

    function el(tag, className, text) {
        var node = document.createElement(tag);
        node.className = className;
        if (text != null) node.textContent = text;
        return node;
    }

    function buildMenuDays() {
        menuDaysEl.innerHTML = '';

        var today = Number(menuState.today) || 0;
        var opened = menuState.opened || {};
        var openedCount = 0;

        for (var day = 1; day <= 25; day++) {
            var isOpened = opened[String(day)] === true;
            if (isOpened) openedCount++;

            var state = 'is-future';
            if (isOpened) state = 'is-opened';
            else if (day === today) state = 'is-today';
            else if (today > 0 && day < today) state = 'is-missed';

            var door = document.createElement('button');
            door.type = 'button';
            door.className = 'day-door ' + state;
            door.dataset.day = String(day);
            door.style.setProperty('--delay', (0.12 + day * 0.016).toFixed(2) + 's');

            var face = el('span', 'day-door-face');
            face.appendChild(el('span', 'day-month', t('month_short')));
            face.appendChild(el('span', 'day-num', String(day)));
            face.appendChild(el('span', 'day-mark', isOpened ? '✓' : (state === 'is-missed' ? '✕' : '')));
            face.appendChild(el('span', 'day-lock'));
            face.appendChild(el('span', 'day-ribbon', t('ribbon_open')));
            face.appendChild(el('span', 'day-knob'));

            door.appendChild(el('span', 'day-door-cavity'));
            door.appendChild(face);
            menuDaysEl.appendChild(door);
        }

        menuProgressCountEl.textContent = openedCount;
        menuBarFillEl.style.width = ((openedCount / 25) * 100).toFixed(1) + '%';

        if (today > 25) menuHintEl.textContent = t('hint_over');
        else if (today > 0 && opened[String(today)] === true) menuHintEl.textContent = t('hint_done');
        else if (today > 0) menuHintEl.textContent = t('hint_today', today);
        else menuHintEl.textContent = t('hint_default');
    }

    function showCalendar(data) {
        var info = data || {};
        applyText(info);

        menuState = {
            today: Number(info.today) || 0,
            opened: info.opened || {},
            preview: info.preview === true
        };

        menuOpen = true;
        menuPending = false;
        clearTimeout(menuHideTimer);
        clearTimeout(menuFallbackTimer);

        buildMenuDays();

        menuEl.classList.remove('play', 'closing');
        void menuEl.offsetWidth; // restart the CSS animations
        menuEl.classList.add('play');
    }

    function hideCalendar() {
        if (!menuOpen && !menuEl.classList.contains('play')) return;

        menuOpen = false;
        menuPending = false;
        clearTimeout(menuHideTimer);
        clearTimeout(menuFallbackTimer);

        menuEl.classList.add('closing');
        menuHideTimer = setTimeout(function () { menuEl.classList.remove('play', 'closing'); }, 320);
    }

    function resetPending() {
        clearTimeout(menuFallbackTimer);
        menuPending = false;
        var door = menuDaysEl.querySelector('.day-door.opening');
        if (door) door.classList.remove('opening');
    }

    function openDoor(door) {
        if (menuPending) return;

        menuPending = true;
        door.classList.add('opening');
        playMenuSound();

        // preview: the door swings, then the board closes
        if (menuState.preview) {
            setTimeout(function () { post('close'); }, 700);
            return;
        }

        post('openDay', { day: Number(door.dataset.day) });

        // if the server never answers, let the player try again
        menuFallbackTimer = setTimeout(resetPending, 4000);
    }

    menuDaysEl.addEventListener('click', function (event) {
        var door = event.target.closest('.day-door');
        if (!door || !door.classList.contains('is-today')) return;
        openDoor(door);
    });

    menuCloseEl.addEventListener('click', function () { post('close'); });

    document.addEventListener('keydown', function (event) {
        if (!menuOpen) return;
        if (event.key === 'Escape') {
            event.preventDefault();
            post('close');
        }
    });

    /* -------------------------------------------------------------- */
    /*  Messages from the client script                               */
    /* -------------------------------------------------------------- */
    window.addEventListener('message', function (event) {
        var data = event.data || {};
        if (data.action === 'showAdvent') showAdvent(data);
        else if (data.action === 'hideAdvent') hideAdvent();
        else if (data.action === 'showCalendar') showCalendar(data);
        else if (data.action === 'hideCalendar') hideCalendar();
        else if (data.action === 'resetPending') resetPending();
    });

    buildSnow(snowEl, 46);
    buildSnow(menuSnowEl, 24);
    buildBokeh();
    buildMenuBulbs();
    buildBulbs();
})();
