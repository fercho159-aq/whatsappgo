#include "messagemodel.h"

#include <QDateTime>

#include <QCoreApplication>
#include <QDebug>
#include <QImage>
#include <QTemporaryDir>
#include <QVariantMap>

#include <algorithm>

namespace {
QVariantMap message(const QString &id, const QString &body = QStringLiteral("hello"))
{
    return {{QStringLiteral("id"), id}, {QStringLiteral("body"), body}};
}
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    MessageListModel model;
    ChatListModel chats;

    bool passed = true;
    const auto require = [&passed](bool condition, const QString &description) {
        if (!condition) {
            passed = false;
            qInfo().noquote() << QStringLiteral("FAIL: ") + description;
        }
    };

    int chatResets = 0;
    int chatMoves = 0;
    int chatChanges = 0;
    QObject::connect(&chats, &QAbstractItemModel::modelReset, &app, [&chatResets] { ++chatResets; });
    QObject::connect(&chats, &QAbstractItemModel::rowsMoved, &app,
                     [&chatMoves](const QModelIndex &, int, int, const QModelIndex &, int) { ++chatMoves; });
    QObject::connect(&chats, &QAbstractItemModel::dataChanged, &app,
                     [&chatChanges](const QModelIndex &, const QModelIndex &, const QList<int> &) { ++chatChanges; });
    const auto chat = [](const QString &jid, const QString &preview) {
        return QVariantMap{{QStringLiteral("jid"), jid},
                           {QStringLiteral("last_message_preview"), preview}};
    };
    chats.sync({chat(QStringLiteral("a@lid"), QStringLiteral("A")),
                chat(QStringLiteral("b@lid"), QStringLiteral("B")),
                chat(QStringLiteral("c@lid"), QStringLiteral("C"))});
    chats.sync({chat(QStringLiteral("c@lid"), QStringLiteral("C updated")),
                chat(QStringLiteral("a@lid"), QStringLiteral("A")),
                chat(QStringLiteral("b@lid"), QStringLiteral("B"))});
    require(chatResets == 0, QStringLiteral("refreshing sidebar chats must not reset the model"));
    require(chatMoves == 1, QStringLiteral("a reordered chat is moved instead of rebuilding every row"));
    require(chatChanges == 1, QStringLiteral("changed chat metadata updates only its row"));
    require(chats.at(0).value(QStringLiteral("jid")).toString() == QStringLiteral("c@lid"),
            QStringLiteral("chat synchronization preserves server ordering"));

    int appended = 0;
    int resets = 0;
    QList<QPair<int, int>> insertions;
    QList<int> changedRows;
    QObject::connect(&model, &MessageListModel::appended, &app, [&appended] { ++appended; });
    QObject::connect(&model, &QAbstractItemModel::modelReset, &app, [&resets] { ++resets; });
    QObject::connect(&model, &QAbstractItemModel::rowsInserted, &app,
                     [&insertions](const QModelIndex &, int first, int last) { insertions.append({first, last}); });
    QObject::connect(&model, &QAbstractItemModel::dataChanged, &app,
                     [&changedRows](const QModelIndex &topLeft, const QModelIndex &, const QList<int> &) {
                         changedRows.append(topLeft.row());
                     });

    // Delegates receive the message as "modelData", the same name the previous
    // list property provided.
    require(model.roleNames().value(MessageListModel::MessageRole) == QByteArrayLiteral("modelData"),
            QStringLiteral("the single role is named modelData"));

    model.reset({message(QStringLiteral("a")), message(QStringLiteral("b"))});
    require(model.count() == 2, QStringLiteral("reset stores the conversation"));
    require(resets == 1, QStringLiteral("reset is reported once"));

    // QML sees newest-first rows for its BottomToTop list. Older history is
    // inserted after the existing view rows, away from the composer edge.
    model.prepend({message(QStringLiteral("x")), message(QStringLiteral("y"))});
    require(model.count() == 4, QStringLiteral("prepend adds the older page"));
    require(resets == 1, QStringLiteral("prepend does not reset the model"));
    require(insertions.size() == 1 && insertions.at(0).first == 2 && insertions.at(0).second == 3,
            QStringLiteral("older history is reported after the visible view rows"));
    require(model.at(0).value(QStringLiteral("id")).toString() == QStringLiteral("x"),
            QStringLiteral("the older page is above the newer messages"));
    require(model.oldest().value(QStringLiteral("id")).toString() == QStringLiteral("x"),
            QStringLiteral("oldest() returns the first message"));
    require(appended == 0, QStringLiteral("an older page is not an arriving message"));

    model.prepend({});
    require(insertions.size() == 1, QStringLiteral("an empty page changes nothing"));

    // A late page can repeat what a refresh already shows; it was drawn twice.
    model.prepend({message(QStringLiteral("x")), message(QStringLiteral("a"))});
    require(insertions.size() == 1 && model.count() == 4,
            QStringLiteral("a page of messages already shown adds nothing"));

    // The message that opened the conversation now continues a group.
    require(changedRows == QList<int>{1}, QStringLiteral("an older page changes only the row it joins"));
    changedRows.clear();

    auto edited = message(QStringLiteral("b"), QStringLiteral("edited"));
    model.upsert(edited);
    require(insertions.size() == 1, QStringLiteral("editing a message inserts no row"));
    require(changedRows.size() == 1 && changedRows.at(0) == 0, QStringLiteral("the edited view row is reported"));
    require(model.at(3).value(QStringLiteral("body")).toString() == QStringLiteral("edited"),
            QStringLiteral("the edit is applied in place"));

    // Receipts repeat the same message; re-emitting would reload its image.
    model.upsert(edited);
    require(changedRows.size() == 1, QStringLiteral("an identical update is ignored"));

    model.upsert(message(QStringLiteral("c")));
    require(model.count() == 5, QStringLiteral("a new message is appended"));
    require(appended == 1, QStringLiteral("appending is announced so the view can follow"));
    require(insertions.size() == 2 && insertions.at(1).first == 0,
            QStringLiteral("the newest message is inserted at the composer edge"));

    model.upsert({});
    require(model.count() == 5, QStringLiteral("a message without an id is rejected"));

    require(model.data(model.index(0, 0), MessageListModel::MessageRole).toMap().value(QStringLiteral("id")).toString()
                == QStringLiteral("c"),
            QStringLiteral("view row zero is the newest message"));
    require(model.viewRowForId(QStringLiteral("x")) == 4
                && model.viewRowForId(QStringLiteral("c")) == 0,
            QStringLiteral("message ids map to newest-first view rows"));
    require(!model.data(model.index(99, 0), MessageListModel::MessageRole).isValid(),
            QStringLiteral("an out-of-range row has no data"));
    require(model.rowCount(model.index(0, 0)) == 0, QStringLiteral("the model is flat"));

    // Media dimensions must be known before QML creates a recycled delegate.
    // Otherwise every thumbnail starts at a guessed height and resizes after
    // decoding, making the conversation jump while it is being scrolled.
    QTemporaryDir mediaDirectory;
    const auto thumbnailPath = mediaDirectory.filePath(QStringLiteral("video-poster.jpg"));
    QImage thumbnail(640, 360, QImage::Format_RGB32);
    thumbnail.fill(Qt::green);
    require(thumbnail.save(thumbnailPath), QStringLiteral("the media-dimension fixture could not be written"));
    model.reset({QVariantMap{
        {QStringLiteral("id"), QStringLiteral("video-dimensions")},
        {QStringLiteral("kind"), QStringLiteral("video")},
        {QStringLiteral("media_thumbnail"), thumbnailPath},
    }});
    require(model.at(0).value(QStringLiteral("preview_width")).toInt() == 640
                && model.at(0).value(QStringLiteral("preview_height")).toInt() == 360,
            QStringLiteral("cached video-poster dimensions were not attached before delegate creation"));

    model.clear();
    require(model.count() == 0 && model.isEmpty(), QStringLiteral("clear empties the conversation"));
    require(model.oldest().isEmpty(), QStringLiteral("an empty conversation has no oldest message"));

    // Receipts land on the messages already on screen and never go backwards.
    model.reset({
        QVariantMap{{QStringLiteral("id"), QStringLiteral("r1")}, {QStringLiteral("status"), QStringLiteral("sent")}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("r2")}, {QStringLiteral("status"), QStringLiteral("read")}},
    });
    changedRows.clear();
    model.applyReceipt({QStringLiteral("r1"), QStringLiteral("r2"), QStringLiteral("absent")}, QStringLiteral("delivered"));
    require(model.at(0).value(QStringLiteral("status")).toString() == QStringLiteral("delivered"),
            QStringLiteral("a sent message was not marked delivered"));
    require(model.at(1).value(QStringLiteral("status")).toString() == QStringLiteral("read"),
            QStringLiteral("a read message was pushed back to delivered"));
    require(changedRows.size() == 1 && changedRows.at(0) == 1,
            QStringLiteral("only the message that changed should be reported"));

    model.applyReceipt({QStringLiteral("r1")}, QStringLiteral("read"), 4000);
    require(model.at(0).value(QStringLiteral("status")).toString() == QStringLiteral("read"),
            QStringLiteral("a delivered message was not marked read"));
	require(model.at(0).value(QStringLiteral("delivered_at")).toLongLong() == 4000
				&& model.at(0).value(QStringLiteral("read_at")).toLongLong() == 4000,
			QStringLiteral("a read receipt did not retain its milestone timestamps"));
	model.applyReceipt({QStringLiteral("r1")}, QStringLiteral("played"), 5000);
	require(model.at(0).value(QStringLiteral("played_at")).toLongLong() == 5000,
			QStringLiteral("a played receipt did not retain its timestamp"));
    changedRows.clear();
    model.applyReceipt({QStringLiteral("r1")}, QStringLiteral("nonsense"));
    require(changedRows.isEmpty() && model.at(0).value(QStringLiteral("status")).toString() == QStringLiteral("played"),
            QStringLiteral("an unknown receipt should change nothing"));

    // A run of voice notes plays through; anything else ends it.
    const auto voice = [](const QString &id) {
        return QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("kind"), QStringLiteral("audio")}};
    };
    const auto text = [](const QString &id) {
        return QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("kind"), QStringLiteral("text")}};
    };
    const QVariantList conversation{
        voice(QStringLiteral("v1")),
        voice(QStringLiteral("v2")),
        QVariantMap{{QStringLiteral("id"), QStringLiteral("gone")}, {QStringLiteral("kind"), QStringLiteral("text")},
                    {QStringLiteral("revoked"), true}},
        voice(QStringLiteral("v3")),
        text(QStringLiteral("t1")),
        voice(QStringLiteral("v4")),
    };
    require(nextAudioAfter(conversation, QStringLiteral("v1")).value(QStringLiteral("id")).toString() == QStringLiteral("v2"),
            QStringLiteral("the next recording does not follow the current one"));
    require(nextAudioAfter(conversation, QStringLiteral("v2")).value(QStringLiteral("id")).toString() == QStringLiteral("v3"),
            QStringLiteral("a deleted message should be stepped over"));
    require(nextAudioAfter(conversation, QStringLiteral("v3")).isEmpty(),
            QStringLiteral("playback should stop when the conversation returns to text"));
    require(nextAudioAfter(conversation, QStringLiteral("v4")).isEmpty(),
            QStringLiteral("the last recording has nothing after it"));
    require(nextAudioAfter(conversation, QStringLiteral("missing")).isEmpty(),
            QStringLiteral("an unknown message has no successor"));
    require(nextAudioAfter(conversation, QString()).isEmpty(),
            QStringLiteral("an empty id has no successor"));

    // Up on an empty composer edits the last thing this account said, so the
    // model has to walk back past everything an edit cannot reach.
    const auto sent = [](const QString &id, const QString &body) {
        return QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("kind"), QStringLiteral("text")},
                           {QStringLiteral("from_me"), true}, {QStringLiteral("body"), body}};
    };
    MessageListModel editable;
    require(editable.lastOwnEditableMessage().isEmpty(),
            QStringLiteral("an empty conversation offered something to edit"));
    editable.reset(QVariantList{
        sent(QStringLiteral("mine-old"), QStringLiteral("first")),
        sent(QStringLiteral("mine-new"), QStringLiteral("second")),
        QVariantMap{{QStringLiteral("id"), QStringLiteral("theirs")}, {QStringLiteral("kind"), QStringLiteral("text")},
                    {QStringLiteral("from_me"), false}, {QStringLiteral("body"), QStringLiteral("reply")}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("mine-photo")}, {QStringLiteral("kind"), QStringLiteral("image")},
                    {QStringLiteral("from_me"), true}},
        QVariantMap{{QStringLiteral("id"), QStringLiteral("mine-gone")}, {QStringLiteral("kind"), QStringLiteral("text")},
                    {QStringLiteral("from_me"), true}, {QStringLiteral("revoked"), true},
                    {QStringLiteral("body"), QStringLiteral("deleted")}},
    });
    const auto candidate = editable.lastOwnEditableMessage();
    require(candidate.value(QStringLiteral("id")).toString() == QStringLiteral("mine-new"),
            QStringLiteral("Up offered %1 rather than the newest message an edit can reach")
                .arg(candidate.value(QStringLiteral("id")).toString()));
    require(candidate.value(QStringLiteral("body")).toString() == QStringLiteral("second"),
            QStringLiteral("the message came back without the text to edit"));

    MessageListModel received;
    received.reset(QVariantList{
        QVariantMap{{QStringLiteral("id"), QStringLiteral("theirs")}, {QStringLiteral("kind"), QStringLiteral("text")},
                    {QStringLiteral("from_me"), false}},
    });
    require(received.lastOwnEditableMessage().isEmpty(),
            QStringLiteral("a conversation this account has not spoken in offered somebody else's message"));

    // The day mark is the model's own working. A message that is replaced -
    // by a reaction, an edit, a downloaded picture - must keep the date pill
    // above it.
    MessageListModel days;
    const auto onDay = [](const QString &id, qint64 timestamp) {
        return QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("kind"), QStringLiteral("text")},
                           {QStringLiteral("timestamp"), timestamp}, {QStringLiteral("body"), id}};
    };
    // Two days: 2026-09-01 and 2026-09-02, in local time.
    const qint64 firstDay = QDateTime(QDate(2026, 9, 1), QTime(9, 0)).toMSecsSinceEpoch();
    const qint64 secondDay = QDateTime(QDate(2026, 9, 2), QTime(9, 0)).toMSecsSinceEpoch();
    days.reset(QVariantList{onDay(QStringLiteral("d1"), firstDay), onDay(QStringLiteral("d2"), secondDay)});
    require(days.byId(QStringLiteral("d2")).value(QStringLiteral("starts_day")).toBool(),
            QStringLiteral("the first message of a day was not marked"));
    auto replaced = onDay(QStringLiteral("d2"), secondDay);
    replaced.insert(QStringLiteral("body"), QStringLiteral("edited"));
    days.upsert(replaced);
    require(days.byId(QStringLiteral("d2")).value(QStringLiteral("body")).toString() == QStringLiteral("edited"),
            QStringLiteral("the replacement did not reach the model"));
    require(days.byId(QStringLiteral("d2")).value(QStringLiteral("starts_day")).toBool(),
            QStringLiteral("replacing a message took its date away"));

    // History sync backfills a conversation that is already open, so a message
    // arriving is not always newer than what is on screen. One from May put at
    // the end is drawn below today's, under a date separator from months ago.
    MessageListModel late;
    int lateAppends = 0;
    QObject::connect(&late, &MessageListModel::appended, &app, [&lateAppends] { ++lateAppends; });
    const qint64 may = QDateTime(QDate(2026, 5, 17), QTime(20, 27)).toMSecsSinceEpoch();
    const qint64 todayMorning = QDateTime(QDate(2026, 9, 28), QTime(16, 21)).toMSecsSinceEpoch();
    const qint64 todayEvening = QDateTime(QDate(2026, 9, 28), QTime(18, 35)).toMSecsSinceEpoch();
    late.reset(QVariantList{onDay(QStringLiteral("morning"), todayMorning),
                            onDay(QStringLiteral("evening"), todayEvening)});
    lateAppends = 0;
    late.upsert(onDay(QStringLiteral("may"), may));
    require(late.count() == 3, QStringLiteral("the backfilled message never reached the model"));
    // at() counts from the oldest message, which is the end the reader scrolls
    // back to.
    require(late.at(2).value(QStringLiteral("id")).toString() == QStringLiteral("evening"),
            QStringLiteral("a message from May was drawn at the end of the conversation"));
    require(late.at(0).value(QStringLiteral("id")).toString() == QStringLiteral("may"),
            QStringLiteral("the backfilled message did not land in its own place"));
    require(lateAppends == 0,
            QStringLiteral("a message that arrived late dragged the reader to the end"));
    require(late.byId(QStringLiteral("evening")).value(QStringLiteral("body")).toString()
                == QStringLiteral("evening"),
            QStringLiteral("inserting in the middle left the id index pointing at the wrong row"));
    require(late.byId(QStringLiteral("may")).value(QStringLiteral("starts_day")).toBool()
                && late.byId(QStringLiteral("morning")).value(QStringLiteral("starts_day")).toBool(),
            QStringLiteral("the date separators were not recomputed around the new message"));

    // A message that really is the newest still goes to the end, and still
    // brings the reader with it.
    late.upsert(onDay(QStringLiteral("newest"),
                      QDateTime(QDate(2026, 9, 28), QTime(19, 0)).toMSecsSinceEpoch()));
    require(late.at(3).value(QStringLiteral("id")).toString() == QStringLiteral("newest"),
            QStringLiteral("a new message did not arrive at the end of the conversation"));
    require(lateAppends == 1, QStringLiteral("a new message did not bring the reader to it"));

    // Consecutive bubbles by one writer are drawn as a group. Its edges are
    // marked by the model, and move with whatever is added or changed beside
    // them: only the rows whose mark moved are reported.
    MessageListModel groups;
    QList<int> regrouped;
    QObject::connect(&groups, &QAbstractItemModel::dataChanged, &app,
                     [&regrouped](const QModelIndex &topLeft, const QModelIndex &, const QList<int> &) {
                         regrouped.append(topLeft.row());
                     });
    const qint64 noon = QDateTime(QDate(2026, 9, 1), QTime(12, 0)).toMSecsSinceEpoch();
    constexpr qint64 minute = 60 * 1000;
    const auto by = [](const QString &id, const QString &sender, qint64 timestamp) {
        return QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("kind"), QStringLiteral("text")},
                           {QStringLiteral("from_me"), sender == QStringLiteral("me")},
                           {QStringLiteral("sender_jid"), sender}, {QStringLiteral("timestamp"), timestamp}};
    };
    // Oldest first: "[" starts a group and "]" ends one.
    const auto shape = [&groups] {
        QString drawn;
        for (int row = groups.count() - 1; row >= 0; --row) {
            const auto shown = groups.data(groups.index(row, 0), MessageListModel::MessageRole).toMap();
            drawn += (shown.value(QStringLiteral("starts_group")).toBool() ? QStringLiteral("[") : QString())
                + shown.value(QStringLiteral("id")).toString()
                + (shown.value(QStringLiteral("ends_group")).toBool() ? QStringLiteral("]") : QString());
        }
        return drawn;
    };
    const auto expect = [&](const QString &wanted, QList<int> rows, const QString &what) {
        std::sort(regrouped.begin(), regrouped.end());
        // A row whose date mark moved as well is reported for each.
        regrouped.erase(std::unique(regrouped.begin(), regrouped.end()), regrouped.end());
        require(shape() == wanted, QStringLiteral("%1: groups are %2, expected %3").arg(what, shape(), wanted));
        require(regrouped == rows, QStringLiteral("%1: the wrong rows were reported").arg(what));
        regrouped.clear();
    };
    const auto ann = QStringLiteral("ann@lid");
    const auto bob = QStringLiteral("bob@lid");
    const auto me = QStringLiteral("me");

    groups.reset(QVariantList{by(QStringLiteral("a"), ann, noon), by(QStringLiteral("b"), ann, noon + minute),
                              by(QStringLiteral("c"), bob, noon + 2 * minute), by(QStringLiteral("d"), bob, noon + 7 * minute),
                              by(QStringLiteral("e"), bob, noon + 12 * minute + 1)});
    regrouped.clear();
    expect(QStringLiteral("[ab][cd][e]"), {}, QStringLiteral("a writer, and a pause over five minutes"));

    groups.upsert(by(QStringLiteral("f"), bob, noon + 13 * minute));
    expect(QStringLiteral("[ab][cd][ef]"), {1}, QStringLiteral("appending to a group"));
    groups.upsert(by(QStringLiteral("g"), me, noon + 14 * minute));
    expect(QStringLiteral("[ab][cd][ef][g]"), {}, QStringLiteral("appending another writer"));

    // Late history lands between two messages that used to touch.
    groups.upsert(by(QStringLiteral("x"), ann, noon + 3 * minute));
    expect(QStringLiteral("[ab][c][x][d][ef][g]"), {3, 5}, QStringLiteral("splitting a group"));
    // The same message, now known to be the other writer's.
    groups.upsert(by(QStringLiteral("x"), bob, noon + 3 * minute));
    expect(QStringLiteral("[ab][cxd][ef][g]"), {3, 4, 5}, QStringLiteral("a replacement that joins both sides"));
    auto withBody = by(QStringLiteral("x"), bob, noon + 3 * minute);
    withBody.insert(QStringLiteral("body"), QStringLiteral("edited"));
    groups.upsert(withBody);
    expect(QStringLiteral("[ab][cxd][ef][g]"), {4}, QStringLiteral("an edit inside a group"));

    groups.setUnreadBoundary(QStringLiteral("x"), 2);
    expect(QStringLiteral("[ab][c][xd][ef][g]"), {4, 5}, QStringLiteral("the unread divider"));
    groups.setUnreadBoundary(QStringLiteral("x"), 3);
    expect(QStringLiteral("[ab][c][xd][ef][g]"), {4}, QStringLiteral("a new unread count alone"));
    groups.setUnreadBoundary(QStringLiteral("b"), 1);
    expect(QStringLiteral("[a][b][cxd][ef][g]"), {4, 5, 6, 7}, QStringLiteral("a divider that moved"));
    groups.setUnreadBoundary({}, 0);
    expect(QStringLiteral("[ab][cxd][ef][g]"), {6, 7}, QStringLiteral("a divider that went away"));

    groups.prepend({by(QStringLiteral("0"), bob, noon - 2 * minute), by(QStringLiteral("1"), ann, noon - minute)});
    regrouped.removeAll(9); // The oldest row, which now carries the date.
    expect(QStringLiteral("[0][1ab][cxd][ef][g]"), {7}, QStringLiteral("an older page that continues the group"));

    auto notice = by(QStringLiteral("s"), QString(), noon + 15 * minute);
    notice.insert(QStringLiteral("kind"), QStringLiteral("system"));
    // This account is named by its phone here and by its LID there.
    auto mine = by(QStringLiteral("h"), QStringLiteral("other-self@lid"), noon + 14 * minute + 1);
    mine.insert(QStringLiteral("from_me"), true);
    groups.reset(QVariantList{by(QStringLiteral("g"), me, noon + 14 * minute), mine, notice,
                              by(QStringLiteral("t"), QString(), noon + 15 * minute + 1)});
    regrouped.clear();
    expect(QStringLiteral("[gh][s][t]"), {}, QStringLiteral("a system message, and this account's two addresses"));

    const qint64 midnight = QDateTime(QDate(2026, 9, 2), QTime(0, 0)).toMSecsSinceEpoch();
    groups.reset(QVariantList{by(QStringLiteral("y"), ann, midnight - minute), by(QStringLiteral("z"), ann, midnight + minute)});
    regrouped.clear();
    expect(QStringLiteral("[y][z]"), {}, QStringLiteral("midnight"));

    return passed ? EXIT_SUCCESS : EXIT_FAILURE;
}
