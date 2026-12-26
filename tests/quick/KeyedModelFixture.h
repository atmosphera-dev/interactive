// SPDX-License-Identifier: LGPL-3.0-or-later
#pragma once

#include <QObject>
#include <QStringList>
#include <QStringListModel>
#include <QtQml/qqmlregistration.h>

// ListModel has no reset, so this supplies a genuine QAbstractItemModel one,
// including with an unchanged row count. Roles are "display" and "edit".
class KeyedModelFixture : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QObject *model READ model CONSTANT FINAL)
public:
    explicit KeyedModelFixture(QObject *parent = nullptr) : QObject(parent) {}
    QObject *model() { return &m_model; }

public slots:
    void replaceAll(const QStringList &keys) { m_model.setStringList(keys); }

private:
    QStringListModel m_model;
};
