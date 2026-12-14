/* MULTIxmastrees gift reveal. Based on phils-xmastrees by Phil. Part of MULTIcore (GPL v3).
   The page only shows: it never takes the mouse or keyboard. */
(function () {
    'use strict';

    var T = {};
    var PLAIN = /^(ru|uk|bg|el|zh|ja|ko|ar|th|vi)$/;

    function $(id) { return document.getElementById(id); }

    var app = $('app');
    var snowEl = $('snow');
    var sparkField = $('sparkField');
    var amountEl = $('amount');
    var labelEl = $('label');

    var hideTimer = null;
    var resetTimer = null;
    var audioCtx = null;

    function t(key) { return T[key] != null ? String(T[key]) : ''; }

    function applyText(data) {
        if (data && data.text) T = data.text;
        document.querySelectorAll('[data-t]').forEach(function (el) { el.textContent = t(el.getAttribute('data-t')); });
        if (data && data.lang) app.classList.toggle('mc-cyrillic', PLAIN.test(data.lang));
    }

    /* ---------- snow (built once, drifts behind the present) ---------- */
    function buildSnow() {
        for (var i = 0; i < 40; i++) {
            var flake = document.createElement('span');
            var size = 2 + Math.random() * 3.5;
            var duration = 7 + Math.random() * 9;

            flake.className = 'xt-flake';
            flake.style.left = Math.random() * 100 + '%';
            flake.style.width = size + 'px';
            flake.style.height = size + 'px';
            flake.style.opacity = 0.4 + Math.random() * 0.45;
            flake.style.animationDuration = duration + 's';
            flake.style.animationDelay = (-Math.random() * duration) + 's';
            flake.style.setProperty('--drift', (Math.random() * 160 - 80) + 'px');

            snowEl.appendChild(flake);
        }
    }

    /* ---------- sparkle burst ---------- */
    function buildSparkles() {
        sparkField.innerHTML = '';
        var count = 30;

        for (var i = 0; i < count; i++) {
            var spark = document.createElement('span');
            var angle = (Math.PI * 2 * i) / count + Math.random() * 0.5;
            var distance = 80 + Math.random() * 150;
            var size = (5 + Math.random() * 5).toFixed(1) + 'px';

            spark.className = 'xt-spark' + (Math.random() > 0.6 ? ' xt-square' : '');
            spark.style.setProperty('--tx', (Math.cos(angle) * distance).toFixed(1) + 'px');
            spark.style.setProperty('--ty', (Math.sin(angle) * distance - 40).toFixed(1) + 'px');
            spark.style.setProperty('--delay', (1.66 + Math.random() * 0.3).toFixed(2) + 's');
            spark.style.width = size;
            spark.style.height = size;

            sparkField.appendChild(spark);
        }
    }

    /* ---------- reward text ---------- */
    function formatReward(reward) {
        var amount = Math.max(1, Math.floor(Number(reward.amount) || 1));

        if (reward.type === 'money') {
            return { amount: '$' + amount.toLocaleString('en-US'), label: reward.label || t('cash_label') };
        }
        return { amount: 'x' + amount, label: reward.label || reward.name || t('ui_gift') };
    }

    /* ---------- chime (made here, no sound file) ---------- */
    function bell(freq, time) {
        var osc = audioCtx.createOscillator();
        var harmonic = audioCtx.createOscillator();
        var gain = audioCtx.createGain();

        osc.type = 'sine';
        osc.frequency.value = freq;
        harmonic.type = 'sine';
        harmonic.frequency.value = freq * 2.01;

        gain.gain.setValueAtTime(0.0001, time);
        gain.gain.exponentialRampToValueAtTime(0.12, time + 0.02);
        gain.gain.exponentialRampToValueAtTime(0.0001, time + 1.5);

        osc.connect(gain);
        harmonic.connect(gain);
        gain.connect(audioCtx.destination);

        osc.start(time);
        harmonic.start(time);
        osc.stop(time + 1.6);
        harmonic.stop(time + 1.6);
    }

    function playChime() {
        try {
            var AudioCtor = window.AudioContext || window.webkitAudioContext;
            if (!AudioCtor) return;
            if (!audioCtx) audioCtx = new AudioCtor();
            if (audioCtx.state === 'suspended') audioCtx.resume();

            var notes = [1046.5, 1318.5, 1568.0, 2093.0];
            var start = audioCtx.currentTime + 0.05;
            notes.forEach(function (freq, index) { bell(freq, start + index * 0.11); });
        } catch (err) {
            /* the chime is a nice extra; never break the reveal */
        }
    }

    /* ---------- show / hide ---------- */
    function showGift(data) {
        var text = formatReward(data.reward || {});
        var duration = Math.max(2500, Number(data.duration) || 8000);

        clearTimeout(hideTimer);
        clearTimeout(resetTimer);

        applyText(data);
        app.classList.remove('xt-play', 'xt-closing');
        void app.offsetWidth; // restart the animations

        amountEl.textContent = text.amount;
        labelEl.textContent = text.label;

        buildSparkles();
        app.classList.add('xt-play');

        if (data.sound !== false) playChime();

        hideTimer = setTimeout(hideGift, duration);
    }

    function hideGift() {
        clearTimeout(hideTimer);
        if (!app.classList.contains('xt-play')) return;
        app.classList.add('xt-closing');
        resetTimer = setTimeout(function () {
            app.classList.remove('xt-play', 'xt-closing');
        }, 750);
    }

    window.addEventListener('message', function (event) {
        var data = event.data || {};
        if (data.action === 'showGift') showGift(data);
        else if (data.action === 'hideGift') hideGift();
    });

    buildSnow();
})();
