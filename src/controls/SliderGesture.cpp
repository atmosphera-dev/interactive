// SPDX-License-Identifier: LGPL-3.0-or-later
#include "SliderGesture.h"

#include <QCoreApplication>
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
        // The template's class is private; its property notifiers are not.
        connect(m_slider.data(), SIGNAL(pressedChanged()), this, SLOT(followPressed()));
        connect(m_slider.data(), SIGNAL(positionChanged()), this, SLOT(followPosition()));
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
        settle();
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
    m_behind = false;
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

void SliderGesture::followPosition()
{
    if (m_phase == Phase::Active)
        m_behind = !m_slider->property("live").toBool();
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

// Leaves the slider as a native release at its current position would.
void SliderGesture::settle()
{
    const QPointer<QQuickItem> slider(m_slider);
    if (!slider)
        return;
    if (m_behind) {
        m_behind = false;
        // Qt keeps the position when the track shrinks, even to nothing, so take the
        // value from there. A C++ property write keeps the consumer's binding, which
        // an assignment in QML would remove, and also moves the handle to its step.
        qreal value = 0;
        if (QMetaObject::invokeMethod(slider.data(), "valueAt", Qt::DirectConnection, Q_RETURN_ARG(qreal, value),
                                      Q_ARG(qreal, slider->property("position").toReal())))
            slider->setProperty("value", value);
        // A handler may have removed the slider, and this with it, or begun another drag.
        if (!slider || m_phase != Phase::Settled)
            return;
    }
    if (m_snapsOnRelease && isOffStep())
        releaseAtHandle();
}

// Whether the handle is away from its value: Qt steps the value of a live drag at
// once, but with SnapOnRelease it moves the handle there on release only.
bool SliderGesture::isOffStep() const
{
    const auto number = [this](const char *name) { return m_slider->property(name).toReal(); };
    const qreal range = number("to") - number("from");
    return !qFuzzyIsNull(range)
        && !qFuzzyCompare(1 + number("position"), 1 + (number("value") - number("from")) / range);
}

// Moves the handle to a value that the slider already has. Writing that value again
// does nothing, and position is read-only, so let Qt release the handle where it is.
void SliderGesture::releaseAtHandle()
{
    const auto number = [this](const char *name) { return m_slider->property(name).toReal(); };
    const auto *handle = m_slider->property("handle").value<QQuickItem *>();
    const bool horizontal = m_slider->property("horizontal").toBool();
    const qreal size = !handle ? 0 : horizontal ? handle->width() : handle->height();
    const qreal length = number(horizontal ? "availableWidth" : "availableHeight") - size;
    // Without travel Qt would read any point as the start of the range.
    if (qFuzzyIsNull(length))
        return;
    // Where Qt reads the current position back, whatever the orientation or mirroring.
    const qreal along = number(horizontal ? "leftPadding" : "topPadding") + size / 2
        + number("visualPosition") * length;
    const QPointF local = horizontal ? QPointF(along, m_slider->height() / 2)
                                     : QPointF(m_slider->width() / 2, along);
    // Building an event updates its device's state, so leave the user's devices out
    // of it. This also keeps the event apart from the press that is being tracked.
    const QPointingDevice device(QStringLiteral("InterActive slider release"), -1, QInputDevice::DeviceType::Mouse,
                                 QPointingDevice::PointerType::Generic, QInputDevice::Capability::Position, 1, 1);
    QMouseEvent release(QEvent::MouseButtonRelease, local, m_slider->mapToScene(local), m_slider->mapToGlobal(local),
                        Qt::LeftButton, Qt::NoButton, Qt::NoModifier, &device);
    // Straight to the slider: the window would look for a grab and other targets.
    QCoreApplication::sendEvent(m_slider.data(), &release);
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
