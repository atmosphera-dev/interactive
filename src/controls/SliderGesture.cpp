// SPDX-License-Identifier: LGPL-3.0-or-later
#include "SliderGesture.h"

#include <QMouseEvent>
#include <QPointerEvent>

namespace InterActive {

void SliderGesture::setSlider(QQuickItem *slider)
{
    if (m_slider == slider)
        return;
    if (m_slider) {
        m_slider->removeEventFilter(this);
        disconnect(m_slider.data(), nullptr, this, nullptr);
    }
    m_slider = slider;
    if (m_slider) {
        m_slider->installEventFilter(this);
        // The template's class is private; its property notifier is not.
        connect(m_slider.data(), SIGNAL(pressedChanged()), this, SLOT(followPressed()));
    }
    emit sliderChanged();
}

void SliderGesture::finish()
{
    if (m_phase != Phase::Active)
        return;
    const QPointer<SliderGesture> guard(this);
    // Consume the drag first: anything below can run a handler that finishes again.
    setPhase(Phase::Settled);
    if (guard)
        takeDeferredValue();
    if (guard)
        emit finished();
    // A handler may have begun another drag, whose grab is not ours to release.
    if (guard && m_phase == Phase::Settled)
        letGo();
}

bool SliderGesture::eventFilter(QObject *watched, QEvent *event)
{
    if (watched != m_slider.data())
        return false;
    switch (event->type()) {
    case QEvent::MouseButtonPress:
        if (static_cast<QMouseEvent *>(event)->button() != Qt::LeftButton)
            return false;
        [[fallthrough]];
    case QEvent::MouseMove:
    case QEvent::MouseButtonRelease:
    case QEvent::TouchBegin:
    case QEvent::TouchUpdate:
    case QEvent::TouchEnd:
        if (!observe(static_cast<QPointerEvent *>(event)))
            return false;
        event->accept();
        return true;
    default:
        return false;
    }
}

bool SliderGesture::tracks(const QPointingDevice *device, int point) const
{
    return m_phase != Phase::Idle && m_device == device && m_point == point;
}

bool SliderGesture::observe(const QPointerEvent *event)
{
    const QPointingDevice *device = event->pointingDevice();
    bool consumed = false;
    for (const QEventPoint &point : event->points()) {
        const bool tracked = tracks(device, point.id());
        // A mouse has one point, so its event type is the precise state.
        const bool pressed = event->type() == QEvent::MouseButtonPress
            || (event->type() != QEvent::MouseMove && event->type() != QEvent::MouseButtonRelease
                && point.state() == QEventPoint::Pressed);
        const bool released = event->type() == QEvent::MouseButtonRelease
            || (event->type() != QEvent::MouseMove && point.state() == QEventPoint::Released);
        if (pressed) {
            // The slider follows one point; a second finger does not start over.
            if (tracked || m_phase != Phase::Active)
                begin(device, point.id());
        } else if (tracked && m_phase == Phase::Settled) {
            // Finished while the press was still being delivered, before Qt gave
            // the slider its grab.
            letGo();
            if (released && tracks(device, point.id()))
                setPhase(Phase::Idle);
            consumed = true;
        } else if (tracked && released) {
            // The slider takes the final position first; see followPressed().
            m_released = true;
        }
    }
    return consumed;
}

void SliderGesture::begin(const QPointingDevice *device, int point)
{
    if (m_phase == Phase::Settled)
        letGo();
    else if (m_phase == Phase::Active)
        end();
    disconnect(m_grabConnection);
    m_device = device;
    m_point = point;
    m_released = false;
    m_grabConnection = connect(device, &QPointingDevice::grabChanged, this,
        [this](QObject *grabber, QPointingDevice::GrabTransition transition,
               const QPointerEvent *, const QEventPoint &eventPoint) {
            followGrab(grabber, transition, eventPoint.id());
        });
    setPhase(Phase::Active);
    emit started();
}

void SliderGesture::followPressed()
{
    // A key release clears pressed as well, while the pointer is still down.
    if (m_phase == Phase::Active && m_released && !m_slider->property("pressed").toBool())
        end();
}

void SliderGesture::followGrab(QObject *grabber, QPointingDevice::GrabTransition transition, int point)
{
    if (grabber != m_slider.data() || !tracks(m_device, point)
        || (transition != QPointingDevice::UngrabExclusive && transition != QPointingDevice::CancelGrabExclusive))
        return;
    if (m_phase == Phase::Settled)
        setPhase(Phase::Idle);
    else
        end();
}

// The pointer is gone: released by the user, or taken away.
void SliderGesture::end()
{
    const bool released = m_released;
    const QPointer<SliderGesture> guard(this);
    setPhase(Phase::Idle);
    if (!guard)
        return;
    if (released)
        emit finished();
    else
        emit canceled();
}

// What a native release does for a slider that is not live. A C++ property write
// keeps the consumer's binding, which an assignment in QML would remove.
void SliderGesture::takeDeferredValue()
{
    if (!m_slider || m_slider->property("live").toBool())
        return;
    qreal value = 0;
    if (QMetaObject::invokeMethod(m_slider.data(), "valueAt", Qt::DirectConnection, Q_RETURN_ARG(qreal, value),
                                  Q_ARG(qreal, m_slider->property("position").toReal())))
        m_slider->setProperty("value", value);
}

void SliderGesture::letGo()
{
    const QPointer<QQuickItem> slider(m_slider);
    if (!slider)
        return;
    slider->setKeepMouseGrab(false);
    slider->setKeepTouchGrab(false);
    slider->ungrabMouse();
    if (slider)
        slider->ungrabTouchPoints();
}

void SliderGesture::setPhase(Phase phase)
{
    if (m_phase == phase)
        return;
    m_phase = phase;
    emit phaseChanged();
}

} // namespace InterActive
