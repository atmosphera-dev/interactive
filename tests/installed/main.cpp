// SPDX-License-Identifier: LGPL-3.0-or-later
#include <Appearance.h>

#include <QColor>
#include <QGuiApplication>
#include <QImage>
#include <QKeySequence>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtTest/QTest>
#include <cstdio>
#include <cstdlib>

namespace {

bool check(bool condition, const char *what)
{
    if (!condition)
        std::fprintf(stderr, "FAIL: %s\n", what);
    return condition;
}

QPoint centerOf(const QQuickItem *item)
{
    return item->mapToScene(QPointF(item->width() / 2, item->height() / 2)).toPoint();
}

void click(QQuickWindow *window, const QQuickItem *item)
{
    QTest::mouseClick(window, Qt::LeftButton, {}, centerOf(item));
}

// Loaded parts and popup rows are in the visual tree, not always the object tree.
QQuickItem *findItem(QQuickItem *root, const char *property, const QString &value)
{
    if (!root || root->property(property).toString() == value)
        return root;
    const auto children = root->childItems();
    for (QQuickItem *child : children) {
        if (QQuickItem *found = findItem(child, property, value))
            return found;
    }
    return nullptr;
}

QImage painted(QQuickWindow *window, const QQuickItem *item)
{
    const QImage image = window->grabWindow();
    const QRectF area = item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
    const qreal scale = image.devicePixelRatio();
    return image.copy(QRectF(area.topLeft() * scale, area.size() * scale).toAlignedRect());
}

// Compare painted pixels near the top and bottom of a button's fill, inside its
// border and corners and clear of the centered label.
bool rendersFill(QQuickWindow *window, const QQuickItem *button, const QColor &expected)
{
    const QImage image = window->grabWindow();
    for (const qreal y : { 3.0, button->height() - 4 }) {
        const QPoint pixel = (button->mapToScene(QPointF(12, y)) * image.devicePixelRatio()).toPoint();
        if (!image.valid(pixel) || image.pixelColor(pixel).rgb() != expected.rgb())
            return false;
    }
    return true;
}

bool moveToRest(QQuickWindow *window, const QQuickItem *button)
{
    QTest::mouseMove(window, QPoint(window->width() - 2, window->height() - 2));
    return QTest::qWaitFor([button] {
        return !button->property("hovered").toBool() && !button->property("down").toBool();
    });
}

// The user decides through the application's own checkbox whether requests pass.
bool allowChanges(QQuickWindow *window, bool allowed)
{
    auto *box = window->findChild<QQuickItem *>("allowChanges");
    if (box && window->property("changesAllowed").toBool() != allowed)
        click(window, box);
    return check(box && window->property("changesAllowed").toBool() == allowed
                     && box->property("checked").toBool() == allowed,
                 "the user sets whether changes are allowed");
}

// Whether exactly one more request reached the application.
bool requested(const QQuickWindow *window, int before, const char *request)
{
    return check(window->property("requests").toInt() == before + 1
                     && window->property("lastRequest").toString() == request,
                 request);
}

bool verifySaveForm(QQuickWindow *window)
{
    auto *row = window->findChild<QQuickItem *>("nameRow");
    auto *field = window->findChild<QQuickItem *>("nameField");
    auto *button = window->findChild<QQuickItem *>("saveButton");
    auto *banner = window->findChild<QQuickItem *>("statusBanner");
    if (!check(row && field && button && banner, "controls and components are created"))
        return false;

    bool ok = check(!button->isEnabled(), "Save starts disabled");
    ok &= check(row->property("message") == "Enter a display name.", "empty field is explained");
    ok &= check(banner->property("message") == "Not saved", "banner starts unsaved");

    QTest::mouseClick(window, Qt::LeftButton, {}, centerOf(field));
    ok &= check(field->hasActiveFocus(), "clicking the field focuses it");
    for (const char key : { 'a', 'v', 'a' })
        QTest::keyClick(window, key);
    ok &= check(field->property("text") == "ava", "typed text reaches the field");
    ok &= check(row->property("message").toString().isEmpty(), "field row clears its message");
    ok &= check(button->isEnabled(), "Save becomes enabled");
    ok &= check(window->property("publications") == 0, "typing alone publishes nothing");

    QTest::mouseClick(window, Qt::LeftButton, {}, centerOf(button));
    ok &= check(window->property("savedName") == "ava", "clicking Save runs its action");
    ok &= check(banner->property("message") == "Saved ava", "banner reports the saved name");
    ok &= check(window->property("publications") == 1, "an immediate Save publishes the edit once");
    return ok;
}

bool verifyClearAndUndo(QQuickWindow *window)
{
    auto *row = window->findChild<QQuickItem *>("nameRow");
    auto *field = window->findChild<QQuickItem *>("nameField");
    auto *button = window->findChild<QQuickItem *>("saveButton");
    auto *clear = findItem(field, "objectName", "iaFieldClear");
    if (!check(clear && clear->isVisible(), "a filled field offers Clear"))
        return false;

    click(window, field);
    bool ok = check(field->hasActiveFocus(), "the saved field takes focus again");
    QTest::keyClick(window, Qt::Key_Tab);
    ok &= check(!field->hasActiveFocus(), "Tab leaves the field");
    ok &= check(window->property("publications") == 1, "leaving a saved field publishes nothing");

    click(window, clear);
    ok &= check(field->property("text").toString().isEmpty(), "Clear empties the field");
    ok &= check(field->hasActiveFocus(), "Clear returns focus to the field");
    ok &= check(!clear->isVisible(), "an empty field offers no Clear");
    ok &= check(row->property("message") == "Enter a display name.", "the cleared field is explained");
    ok &= check(!button->isEnabled(), "Save is disabled for the cleared field");
    ok &= check(window->property("publications") == 1, "Clear waits for the edit to finish");

    QTest::keySequence(window, QKeySequence(QKeySequence::Undo));
    ok &= check(field->property("text") == "ava", "undo restores the cleared text");
    ok &= check(clear->isVisible() && button->isEnabled(), "undo brings the actions back");

    QTest::keyClick(window, Qt::Key_End);
    QTest::keyClick(window, 'x');
    QTest::keyClick(window, Qt::Key_Return);
    ok &= check(window->property("publications") == 2 && window->property("publishedName") == "avax",
                "Enter publishes the finished edit");
    QTest::keyClick(window, Qt::Key_Tab);
    ok &= check(!field->hasActiveFocus() && window->property("publications") == 2,
                "leaving after Enter publishes nothing more");
    ok &= check(window->property("savedName") == "ava", "only Save changes the saved name");
    return ok;
}

bool verifySettingReset(QQuickWindow *window)
{
    auto *row = window->findChild<QQuickItem *>("alertsRow");
    auto *toggle = window->findChild<QQuickItem *>("alertsSwitch");
    // Every row has a reset action; use the one this row owns.
    auto *reset = row ? row->findChild<QQuickItem *>("iaRowReset") : nullptr;
    if (!check(row && toggle && reset, "the settings row and its reset action are created"))
        return false;

    bool ok = check(!reset->isVisible(), "an unchanged setting offers no reset");
    QTest::mouseClick(window, Qt::LeftButton, {}, centerOf(toggle));
    ok &= check(!window->property("alerts").toBool(), "the switch changes the setting");
    ok &= check(reset->isVisible(), "a changed setting offers reset");

    QTest::mouseClick(window, Qt::LeftButton, {}, centerOf(reset));
    ok &= check(window->property("alerts").toBool(), "reset restores the setting");
    ok &= check(toggle->property("checked").toBool(), "the switch shows the restored value");
    ok &= check(!reset->isVisible(), "reset is withdrawn once the setting is restored");
    ok &= check(window->property("savedName") == "ava", "reset leaves other values alone");
    return ok;
}

// Refuses, then accepts, a click on a choice that is off. `surface` is everything
// the choice may repaint, such as the other radio button.
bool verifyControlledChoice(QQuickWindow *window, const char *name, const char *surfaceName,
                            const char *setting, const QVariant &accepted, const char *request)
{
    auto *choice = window->findChild<QQuickItem *>(name);
    auto *surface = window->findChild<QQuickItem *>(surfaceName);
    if (!check(choice && surface, name) || !allowChanges(window, false))
        return false;
    const QVariant initial = window->property(setting);
    bool ok = check(!choice->property("checked").toBool() && initial != accepted, "the choice starts off");
    ok &= check(moveToRest(window, choice), "the choice is at rest");
    const QImage off = painted(window, surface);

    int before = window->property("requests").toInt();
    click(window, choice);
    ok &= requested(window, before, request);
    ok &= check(window->property(setting) == initial, "a refused choice keeps the setting");
    ok &= check(!choice->property("checked").toBool(), "a refused choice stays off");
    ok &= check(moveToRest(window, choice), "the refused choice returns to rest");
    ok &= check(painted(window, surface) == off, "a refused choice looks as it did");

    ok &= allowChanges(window, true);
    before = window->property("requests").toInt();
    click(window, choice);
    ok &= requested(window, before, request);
    ok &= check(window->property(setting) == accepted, "an accepted choice changes the setting");
    ok &= check(choice->property("checked").toBool(), "an accepted choice turns on");
    ok &= check(moveToRest(window, choice), "the accepted choice returns to rest");
    ok &= check(painted(window, surface) != off, "an accepted choice is painted");
    return ok;
}

bool verifyControlledChoices(QQuickWindow *window)
{
    bool ok = verifyControlledChoice(window, "onTopSwitch", "onTopSwitch", "alwaysOnTop", true,
                                     "alwaysOnTop=true");
    // The switch still has focus from the accepted click.
    const int before = window->property("requests").toInt();
    QTest::keyClick(window, Qt::Key_Space);
    ok &= requested(window, before, "alwaysOnTop=false");
    ok &= check(!window->property("alwaysOnTop").toBool(), "Space turns the switch off again");

    ok &= verifyControlledChoice(window, "previewsCheck", "previewsCheck", "previews", true, "previews=true");
    ok &= verifyControlledChoice(window, "weeklyRadio", "deliveryChoices", "delivery", "weekly",
                                 "delivery=weekly");
    auto *daily = window->findChild<QQuickItem *>("dailyRadio");
    ok &= check(daily && !daily->property("checked").toBool(), "the other radio button turns off");
    return ok;
}

bool chooseFromPopup(QQuickWindow *window, QQuickItem *combo, const QString &label)
{
    click(window, combo);
    auto *popup = combo->property("popup").value<QObject *>();
    if (!check(popup && QTest::qWaitFor([popup] { return popup->property("opened").toBool(); }),
               "clicking the combo opens its popup"))
        return false;
    auto *list = popup->property("contentItem").value<QQuickItem *>();
    QQuickItem *row = nullptr;
    if (!check(QTest::qWaitFor([&] {
                   row = findItem(list, "text", label);
                   return row && row->height() > 0;
               }), "the popup lists the choice"))
        return false;
    click(window, row);
    return check(QTest::qWaitFor([popup] { return !popup->property("visible").toBool(); }),
                 "choosing closes the popup");
}

bool verifyKeyedCombo(QQuickWindow *window)
{
    auto *combo = window->findChild<QQuickItem *>("positionCombo");
    auto *label = findItem(combo, "objectName", "iaComboLabel");
    if (!check(label, "the combo and its label are created") || !allowChanges(window, false))
        return false;
    bool ok = check(label->property("text") == "Bottom right", "the combo shows the setting's row");

    int before = window->property("requests").toInt();
    if (!chooseFromPopup(window, combo, "Top right"))
        return false;
    ok &= requested(window, before, "position=top-right");
    ok &= check(window->property("position") == "bottom-right", "a refused position keeps the setting");
    ok &= check(label->property("text") == "Bottom right", "a refused position keeps the label");

    ok &= allowChanges(window, true);
    before = window->property("requests").toInt();
    if (!chooseFromPopup(window, combo, "Top right"))
        return false;
    ok &= requested(window, before, "position=top-right");
    ok &= check(window->property("position") == "top-right", "an accepted position changes the setting");
    ok &= check(label->property("text") == "Top right", "the combo shows the accepted position");

    before = window->property("requests").toInt();
    QTest::keyClick(window, Qt::Key_Down);
    ok &= requested(window, before, "position=bottom-right");
    ok &= check(label->property("text") == "Bottom right", "the closed combo follows the arrow key");
    return ok;
}

// Where the center of a horizontal slider's handle belongs for a value.
QPoint handlePoint(const QQuickItem *slider, const QQuickItem *handle, qreal value)
{
    const qreal from = slider->property("from").toReal();
    const qreal position = (value - from) / (slider->property("to").toReal() - from);
    const qreal span = slider->property("availableWidth").toReal() - handle->width();
    const qreal x = slider->property("leftPadding").toReal() + handle->width() / 2 + position * span;
    return slider->mapToScene(QPointF(x, slider->height() / 2)).toPoint();
}

bool verifyDeferredSlider(QQuickWindow *window)
{
    auto *row = window->findChild<QQuickItem *>("hideDelayRow");
    auto *slider = row ? row->property("focusTarget").value<QQuickItem *>() : nullptr;
    auto *handle = slider ? slider->property("handle").value<QQuickItem *>() : nullptr;
    auto *readout = findItem(row, "objectName", "iaValueReadout");
    auto *reset = findItem(row, "objectName", "iaRowReset");
    if (!check(handle && readout && reset, "the slider row's parts are created"))
        return false;
    const auto shows = [&](int value, const char *text) {
        return readout->property("text") == text
            && std::abs(centerOf(handle).x() - handlePoint(slider, handle, value).x()) <= 1;
    };

    bool ok = check(shows(2000, "2.0 s"), "the slider shows the setting");
    ok &= check(!reset->isVisible(), "the default delay offers no reset");
    for (const bool allowed : { false, true }) {
        ok &= allowChanges(window, allowed);
        const int before = window->property("requests").toInt();
        const QPoint target = handlePoint(slider, handle, 3000);
        QTest::mousePress(window, Qt::LeftButton, {}, centerOf(handle));
        QTest::mouseMove(window, handlePoint(slider, handle, 2500));
        QTest::mouseMove(window, target);
        ok &= check(row->property("pressed").toBool(), "the drag is in progress");
        ok &= check(shows(3000, "3.0 s"), "the drag previews its value");
        ok &= check(window->property("requests").toInt() == before, "nothing is requested before release");
        ok &= check(window->property("hideDelay") == 2000, "the setting waits for release");

        QTest::mouseRelease(window, Qt::LeftButton, {}, target);
        ok &= check(!row->property("pressed").toBool(), "release ends the drag");
        ok &= requested(window, before, "hideDelay=3000");
        ok &= check(window->property("hideDelay") == (allowed ? 3000 : 2000),
                    "release changes the setting only if allowed");
        ok &= check(allowed ? shows(3000, "3.0 s") : shows(2000, "2.0 s"),
                    "the released slider shows the setting");
        ok &= check(reset->isVisible() == allowed, "only a changed delay offers reset");
    }

    for (const bool allowed : { false, true }) {
        ok &= allowChanges(window, allowed);
        const int before = window->property("requests").toInt();
        click(window, reset);
        ok &= requested(window, before, "hideDelay=2000");
        ok &= check(allowed ? shows(2000, "2.0 s") : shows(3000, "3.0 s"),
                    "reset moves the slider only if allowed");
        ok &= check(reset->isVisible() != allowed, "reset stays until the delay is restored");
    }
    ok &= check(window->property("position") == "bottom-right" && window->property("delivery") == "weekly"
                    && window->property("previews").toBool(),
                "resetting the delay leaves other settings alone");
    return ok;
}

bool verifyLiveAccent(QQuickWindow *window, InterActive::Appearance *appearance)
{
    auto *button = window->findChild<QQuickItem *>("saveButton");
    const QColor accent("#8657b8");
    const QColor initial = button->property("backgroundColor").value<QColor>();
    bool ok = check(moveToRest(window, button), "the button returns to rest");
    ok &= check(initial != accent, "the button starts with the default accent");
    ok &= check(rendersFill(window, button, initial), "the button paints the default accent");

    appearance->setInput({ { "tokens", QVariantMap { { "colors", QVariantMap { { "accent", "#8657b8" } } } } } });
    ok &= check(appearance->diagnostics().isEmpty(), "the accent input is accepted");
    ok &= check(button->property("backgroundColor").value<QColor>() == accent,
                "the live button follows the new accent");
    ok &= check(rendersFill(window, button, accent), "the button paints the new accent");
    ok &= check(window->property("savedName") == "ava", "the accent change keeps application state");
    return ok;
}

} // namespace

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QQmlApplicationEngine engine;
    bool ok = true;
    QObject::connect(&engine, &QQmlEngine::warnings, &app, [&ok](const QList<QQmlError> &) {
        ok = check(false, "QML loads and runs without warnings");
    });
#ifdef INTERACTIVE_QML_IMPORT_PATH
    engine.addImportPath(QStringLiteral(INTERACTIVE_QML_IMPORT_PATH));
#endif
    engine.loadFromModule("InstalledConsumer", "Main");
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0));
    if (!check(window, "the application window loads"))
        return 1;
    auto *appearance = engine.singletonInstance<InterActive::Appearance *>(
        "InterActive.Foundation", "Appearance");
    if (!check(appearance, "C++ reaches the engine's Appearance singleton"))
        return 1;
    window->requestActivate();
    if (!check(QTest::qWaitForWindowExposed(window) && QTest::qWaitForWindowActive(window),
               "the window becomes active"))
        return 1;

    ok &= verifySaveForm(window);
    ok &= verifyClearAndUndo(window);
    ok &= verifySettingReset(window);
    ok &= verifyControlledChoices(window);
    ok &= verifyKeyedCombo(window);
    ok &= verifyDeferredSlider(window);
    ok &= verifyLiveAccent(window, appearance);
    if (!ok)
        return 1;
    std::puts("InterActive installed consumer: PASS");
    return 0;
}
