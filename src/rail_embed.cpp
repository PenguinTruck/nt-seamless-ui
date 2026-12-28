#include "rail_embed.h"
#include "backend_bridge.h"

#include <QColor>
#include <cmath>

RailEmbedHelper::RailEmbedHelper(BackendBridge *bridge, QObject *parent)
    : QObject(parent)
    , m_bridge(bridge)
    , m_resizeTimer(new QTimer(this))
{
    m_resizeTimer->setSingleShot(true);
    m_resizeTimer->setInterval(45);
    connect(m_resizeTimer, &QTimer::timeout, this, &RailEmbedHelper::sendResize);

    if (m_bridge) {
        connect(m_bridge, &BackendBridge::rpcFinished, this,
                [this](int id, const QVariant &result, const QString &error) {
            if (id != m_bindReqId) return;
            m_bindReqId = -1;
            const bool ok = error.isEmpty() && result.toMap().value(QStringLiteral("ok")).toBool();
            if (ok && !m_bound) {
                m_bound = true;
                emit boundChanged();
                emit bindSucceeded();
            }
        });
    }
}

RailEmbedHelper::~RailEmbedHelper() {
    release();
}

void RailEmbedHelper::attach(QQuickWindow *parentWin, const QString &bottleName, const QString &wmClass) {
    release();
    if (!parentWin) return;
    m_bottleName = bottleName;
    m_wmClass = wmClass;
    m_child = new QWindow(parentWin);
    m_child->setFlags(Qt::Widget);
    m_child->setGeometry(0, 0, 540, 480);
    m_child->create();
    m_child->show();
}

void RailEmbedHelper::setArea(int x, int y, int w, int h) {
    if (!m_child) return;
    const int cw = std::max(200, w);
    const int ch = std::max(200, h);
    m_child->setGeometry(x, y, cw, ch);
    if (m_bound) {
        m_resizeTimer->start();
    }
}

int RailEmbedHelper::physW() const {
    if (!m_child) return 540;
    const double dpr = m_child->devicePixelRatio() > 0 ? m_child->devicePixelRatio() : 1.0;
    return std::max(200, static_cast<int>(std::lround(m_child->width() * dpr)));
}

int RailEmbedHelper::physH() const {
    if (!m_child) return 480;
    const double dpr = m_child->devicePixelRatio() > 0 ? m_child->devicePixelRatio() : 1.0;
    return std::max(200, static_cast<int>(std::lround(m_child->height() * dpr)));
}

void RailEmbedHelper::tryBind() {
    if (!m_child || !m_bridge || m_bound || m_bindReqId >= 0) return;
    const quint64 xid = static_cast<quint64>(m_child->winId());
    if (!xid) return;
    const QString line = QStringLiteral("EMBED\t%1\t%2\t%3\t%4")
                             .arg(m_wmClass)
                             .arg(QString::number(xid, 16))
                             .arg(physW())
                             .arg(physH());
    m_bindReqId = m_bridge->call(QStringLiteral("send_rail_ctl"), {
        {QStringLiteral("name"), m_bottleName},
        {QStringLiteral("line"), line},
    });
}

void RailEmbedHelper::sendResize() {
    if (!m_child || !m_bridge || !m_bound) return;
    const quint64 xid = static_cast<quint64>(m_child->winId());
    if (!xid) return;
    const QString line = QStringLiteral("EMBED_RESIZE\t%1\t%2\t%3")
                             .arg(QString::number(xid, 16))
                             .arg(physW())
                             .arg(physH());
    m_bridge->call(QStringLiteral("send_rail_ctl"), {
        {QStringLiteral("name"), m_bottleName},
        {QStringLiteral("line"), line},
    });
}

void RailEmbedHelper::release() {
    m_resizeTimer->stop();
    m_bindReqId = -1;
    if (m_child) {
        if (m_bound && m_bridge) {
            const quint64 xid = static_cast<quint64>(m_child->winId());
            if (xid) {
                const QString line = QStringLiteral("UNEMBED\t%1").arg(QString::number(xid, 16));
                m_bridge->call(QStringLiteral("send_rail_ctl"), {
                    {QStringLiteral("name"), m_bottleName},
                    {QStringLiteral("line"), line},
                });
            }
        }
        m_child->hide();
        delete m_child;
        m_child = nullptr;
    }
    if (m_bound) {
        m_bound = false;
        emit boundChanged();
    }
}
