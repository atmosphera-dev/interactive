// SPDX-License-Identifier: LGPL-3.0-or-later
#pragma once

#include <QObject>
#include <QPointer>
#include <QPointingDevice>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class QEventPoint;
class QPointerEvent;

namespace InterActive {

// Controls implementation detail: tells one pointer drag of a slider from key and
// wheel steps, and its release from a lost grab. It only observes native input,
// until finish() ends a drag whose button or finger is still down.
class SliderGesture : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickItem *slider READ slider WRITE setSlider NOTIFY sliderChanged FINAL)
    Q_PROPERTY(bool active READ isActive NOTIFY phaseChanged FINAL)
    // Finished early: the rest of this press no longer belongs to the user's edit.
    Q_PROPERTY(bool settled READ isSettled NOTIFY phaseChanged FINAL)
    Q_PROPERTY(bool snapsOnRelease MEMBER m_snapsOnRelease NOTIFY snapsOnReleaseChanged FINAL)
public:
    explicit SliderGesture(QObject *parent = nullptr) : QObject(parent) {}

    QQuickItem *slider() const { return m_slider; }
    void setSlider(QQuickItem *slider);
    bool isActive() const { return m_phase == Phase::Active; }
    bool isSettled() const { return m_phase == Phase::Settled; }

    // Whether the handle moved while the slider was not live, so that its value is
    // still behind. Turning live on does not catch up by itself.
    Q_INVOKABLE bool isBehind() const { return m_behind; }
    // Ends the drag at its current position and releases the slider's grab.
    Q_INVOKABLE void finish();

Q_SIGNALS:
    void sliderChanged();
    void phaseChanged();
    void snapsOnReleaseChanged();
    // Before the press moves the handle.
    void started();
    void finished();
    void canceled();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private Q_SLOTS:
    void followPressed();
    void followPosition();

private:
    enum class Phase { Idle, Active, Settled };

    bool tracks(const QPointingDevice *device, int point) const;
    // Returns whether the slider must not see the event.
    bool observe(const QPointerEvent *event);
    void begin(const QPointingDevice *device, int point);
    void followGrab(QObject *grabber, QPointingDevice::GrabTransition transition, int point);
    void end();
    void settle();
    bool isOffStep() const;
    void releaseAtHandle();
    void letGo();
    void setPhase(Phase phase);

    QPointer<QQuickItem> m_slider;
    QPointer<const QPointingDevice> m_device;
    QMetaObject::Connection m_grabConnection;
    int m_point = -1;
    Phase m_phase = Phase::Idle;
    bool m_released = false;
    bool m_behind = false;
    bool m_snapsOnRelease = false;
};

} // namespace InterActive
