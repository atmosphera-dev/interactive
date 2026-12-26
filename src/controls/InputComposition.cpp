// SPDX-License-Identifier: LGPL-3.0-or-later
#include "InputComposition.h"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QInputMethod>
#include <QInputMethodEvent>
#include <QPointer>
#include <QQuickItem>

namespace InterActive {

namespace {
// Some input methods, such as Fcitx, answer a reset by committing the text.
class InputMethodBlocker final : public QObject
{
protected:
    bool eventFilter(QObject *, QEvent *event) override { return event->type() == QEvent::InputMethod; }
};
}

void InputComposition::cancel(QQuickItem *editor) const
{
    cancel(editor, [editor] {
        // The input method serves the focus object only; leave another editor's alone.
        if (QGuiApplication::focusObject() == editor)
            QGuiApplication::inputMethod()->reset();
    });
}

void InputComposition::cancel(QQuickItem *editor, const std::function<void()> &reset)
{
    if (!editor)
        return;
    const QPointer<QQuickItem> guard(editor);
    {
        InputMethodBlocker blocker; // Watches this editor, and only until reset returns.
        editor->installEventFilter(&blocker);
        reset();
    }
    if (!guard)
        return;
    QInputMethodEvent empty;
    QCoreApplication::sendEvent(editor, &empty);
}

} // namespace InterActive
