// SPDX-License-Identifier: LGPL-3.0-or-later
#pragma once

#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

namespace InterActive {

// Controls implementation detail: tell a native switch drag from a tap. Qt keeps
// the mouse or touch grab for a drag only.
class ChoiceDrag : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
public:
    explicit ChoiceDrag(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE bool held(QQuickItem *control) const;
    // Ends the drag, so that neither this release nor a later tap acts on it.
    // Returns whether there was one.
    Q_INVOKABLE bool release(QQuickItem *control) const;
};

} // namespace InterActive
