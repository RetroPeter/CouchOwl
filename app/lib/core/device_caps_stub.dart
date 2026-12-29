/// Außerhalb des Browsers spielt der eingebaute Abspielkern jedes Format.
bool get playsEverything => true;

bool canPlay(String mime) => true;

/// Vollbild gibt es nur im Browser; die Apps füllen den Bildschirm ohnehin.
bool get canFullscreen => false;
bool get isFullscreen => false;
void toggleFullscreen() {}
