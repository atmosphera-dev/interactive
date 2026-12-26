// SPDX-License-Identifier: LGPL-3.0-or-later
#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>
#include <functional>

class QQuickItem;

namespace InterActive {

// Controls implementation detail: drop an editor's unfinished input method text.
class InputComposition : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
public:
    explicit InputComposition(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE void cancel(QQuickItem *editor) const;
    // reset asks the input method to forget the composition. It may run any code.
    static void cancel(QQuickItem *editor, const std::function<void()> &reset);
};

} // namespace InterActive
