// Färbt den Ladebildschirm nach der Darstellung, die in den Einstellungen gewählt ist.
// Die App merkt sie sich im Browser; ohne Wahl oder bei „Wie das System“ entscheidet
// weiter das System.
(function () {
  try {
    var saved = localStorage.getItem('flutter.appearance');
    var look = saved ? JSON.parse(saved) : null;
    if (look === 'light') document.documentElement.dataset.look = 'light';
    if (look === 'dark' || look === 'oled') document.documentElement.dataset.look = 'dark';
  } catch (e) {
    // Ohne Zugriff auf den Speicher bleibt es bei der Farbe des Systems
  }
})();
