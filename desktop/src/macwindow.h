#pragma once

class QWindow;

// The window has no title bar, but macOS still draws the title over whatever
// is there. Qt has no switch for that; the title itself stays, for Mission
// Control and screen readers.
void hideMacWindowTitle(QWindow *window);
