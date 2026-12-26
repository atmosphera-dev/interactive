// SPDX-License-Identifier: LGPL-3.0-or-later
#include <Appearance.h>

#include <QColor>
#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtTest/QTest>
#include <cstdio>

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

QImage grabItem(QQuickWindow *window, const QQuickItem *item)
{
    const QImage image = window->grabWindow();
    const QRectF bounds = item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
    const qreal dpr = image.devicePixelRatio();
    return image.copy(QRectF(bounds.topLeft() * dpr, bounds.size() * dpr).toRect());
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

    QTest::mouseClick(window, Qt::LeftButton, {}, centerOf(button));
    ok &= check(window->property("savedName") == "ava", "clicking Save runs its action");
    ok &= check(banner->property("message") == "Saved ava", "banner reports the saved name");
    return ok;
}

bool verifyLiveAccent(QQuickWindow *window, InterActive::Appearance *appearance)
{
    auto *button = window->findChild<QQuickItem *>("saveButton");
    const QColor accent("#8657b8");
    const QImage before = grabItem(window, button);
    bool ok = check(!before.isNull(), "the button renders");
    ok &= check(button->property("backgroundColor").value<QColor>() != accent,
                "the button starts with the default accent");

    appearance->setInput({ { "tokens", QVariantMap { { "colors", QVariantMap { { "accent", "#8657b8" } } } } } });
    ok &= check(appearance->diagnostics().isEmpty(), "the accent input is accepted");
    ok &= check(button->property("backgroundColor").value<QColor>() == accent,
                "the live button follows the new accent");
    ok &= check(grabItem(window, button) != before, "the rendered button changes with the accent");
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
    ok &= verifyLiveAccent(window, appearance);
    if (!ok)
        return 1;
    std::puts("InterActive installed consumer: PASS");
    return 0;
}
