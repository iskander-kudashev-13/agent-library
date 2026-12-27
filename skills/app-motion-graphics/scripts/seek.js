// Кадры снимаются по времени, а не в реальном темпе: все CSS-анимации на паузе,
// время выставляем руками. То, что движется от JS (счётчики), считай в window.onSeek(ms).
window.seek = (ms) => {
    for (const a of document.getAnimations()) {
        a.pause();
        a.currentTime = ms;
    }
    window.onSeek?.(ms);
};
