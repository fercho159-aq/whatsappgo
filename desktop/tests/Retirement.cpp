#include "retirement.h"

#include <QCoreApplication>
#include <QSettings>
#include <QTemporaryDir>

#include <cstdio>

static int testFailure(int line)
{
    std::fprintf(stderr, "Retirement.cpp:%d failed\n", line);
    return EXIT_FAILURE;
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QTemporaryDir directory;
    QCoreApplication::setOrganizationName(QStringLiteral("RetirementTest"));
    QCoreApplication::setApplicationName(QStringLiteral("RetirementTest"));
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, directory.path());

    int stops = 0;
    {
        Retirement retirement;
        QObject::connect(&retirement, &Retirement::stopRequested, [&] { ++stops; });
        // No answer, a page that is not JSON and a value of the wrong type
        // must never lock anybody out.
        for (const auto *answer : {"", "<html>", "{}", "{\"retired\":\"true\"}", "{\"retired\":false}"})
            retirement.apply(answer);
        if (retirement.retired() || stops != 0)
            return testFailure(__LINE__);
        retirement.apply("{\"retired\":true,\"message\":\"bye\"}");
        retirement.apply("{\"retired\":true,\"message\":\"bye\"}");
        if (!retirement.retired() || retirement.message() != QStringLiteral("bye") || stops != 1)
            return testFailure(__LINE__);
    }
    // Offline at the next start: still retired. Then allowed again.
    Retirement next;
    QObject::connect(&next, &Retirement::stopRequested, [&] { ++stops; });
    next.apply({});
    if (!next.retired() || stops != 2)
        return testFailure(__LINE__);
    next.apply("{\"retired\":false}");
    if (next.retired() || !next.restored())
        return testFailure(__LINE__);
    // Allowed again before this run had stopped anything: nothing to reopen.
    next.apply("{\"retired\":true}");
    Retirement early;
    early.apply("{\"retired\":false}");
    return early.retired() || early.restored() ? testFailure(__LINE__) : EXIT_SUCCESS;
}
