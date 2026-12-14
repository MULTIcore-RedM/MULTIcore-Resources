// MULTIchurchbells :: bell player
// One audio per bell id. The client (client/main.lua) tells it what to play and how loud.
// Messages: play {id, loop, volume}, volume {id, volume}, pause {id}, stop {id}, stopAll.

const SOUND = 'sounds/churchbell.ogg';
const sounds = {};

function clamp(v) {
    v = Number(v) || 0;
    return v < 0 ? 0 : (v > 1 ? 1 : v);
}

function remove(id) {
    const s = sounds[id];
    if (!s) return;
    s.audio.pause();
    s.audio.removeAttribute('src');
    s.audio.load();
    delete sounds[id];
}

function get(id, loop) {
    let s = sounds[id];
    if (!s) {
        const audio = new Audio(SOUND);
        audio.loop = loop;
        audio.volume = 0;
        audio.preload = 'auto';
        s = { audio: audio, target: 0, stopping: false };
        if (!loop) audio.addEventListener('ended', () => remove(id));
        sounds[id] = s;
    }
    return s;
}

window.addEventListener('message', (event) => {
    const d = event.data || {};
    const id = String(d.id || '');
    switch (d.action) {
        case 'play': {
            const s = get(id, d.loop !== false);
            s.stopping = false;
            s.target = clamp(d.volume);
            if (s.audio.paused) {
                const p = s.audio.play();
                if (p && p.catch) p.catch(() => {});
            }
            break;
        }
        case 'volume': {
            const s = sounds[id];
            if (s && !s.stopping) s.target = clamp(d.volume);
            break;
        }
        case 'pause': {
            const s = sounds[id];
            if (s) {
                s.target = 0;
                s.audio.pause();
            }
            break;
        }
        case 'stop': {
            const s = sounds[id];
            if (s) {
                if (s.audio.paused) remove(id);
                else { s.target = 0; s.stopping = true; } // fades out, then goes
            }
            break;
        }
        case 'stopAll':
            Object.keys(sounds).forEach(remove);
            break;
    }
});

// Tell the client the page is ready, so no message is sent before it can be heard.
fetch(`https://${GetParentResourceName()}/ready`, { method: 'POST', body: '{}' }).catch(() => {});

// Smooth every volume change so walking past a bell never jumps.
setInterval(() => {
    for (const id of Object.keys(sounds)) {
        const s = sounds[id];
        const a = s.audio;
        const diff = s.target - a.volume;
        if (Math.abs(diff) < 0.01) a.volume = s.target;
        else a.volume = clamp(a.volume + diff * 0.3);
        if (s.stopping && a.volume <= 0.001) remove(id);
    }
}, 50);
