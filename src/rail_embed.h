#pragma once

#include <QObject>
#include <QQuickWindow>
#include <QTimer>
#include <QWindow>

class BackendBridge;

class RailEmbedHelper : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool bound READ isBound NOTIFY boundChanged)

public:
    explicit RailEmbedHelper(BackendBridge *bridge, QObject *parent = nullptr);
    ~RailEmbedHelper() override;

    bool isBound() const { return m_bound; }

    Q_INVOKABLE void attach(QQuickWindow *parentWin, const QString &bottleName, const QString &wmClass);
    Q_INVOKABLE void setArea(int x, int y, int w, int h);
    Q_INVOKABLE void tryBind();
    Q_INVOKABLE void release();

signals:
    void boundChanged();
    void bindSucceeded();

private:
    void sendResize();
    int physW() const;
    int physH() const;

    BackendBridge *m_bridge = nullptr;
    QWindow *m_child = nullptr;
    QString m_bottleName;
    QString m_wmClass;
    bool m_bound = false;
    int m_bindReqId = -1;
    QTimer *m_resizeTimer = nullptr;
};
