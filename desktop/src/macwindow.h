#pragma once

class QString;
class QWindow;

// The window has no title bar, but macOS still draws the title over whatever
// is there. Qt has no switch for that; the title itself stays, for Mission
// Control and screen readers.
void hideMacWindowTitle(QWindow *window);

// Shows a local file in Quick Look, over the application's own window.
void previewMacFile(const QString &path, const QString &title);
