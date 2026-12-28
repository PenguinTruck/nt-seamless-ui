#pragma once

#include <QObject>
#include <QProcess>
#include <QQuickWindow>
#include <QVariant>
#include <QVariantMap>

class BackendBridge : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool darkPalette READ isDarkPalette CONSTANT)
    Q_PROPERTY(bool rpcAlive READ isRpcAlive NOTIFY rpcAliveChanged)
    Q_PROPERTY(QString bottleBin READ bottleBin CONSTANT)
    Q_PROPERTY(QString screenshotDir READ screenshotDir CONSTANT)

public:
    explicit BackendBridge(bool darkPalette, const QString &screenshotDir = QString(), QObject *parent = nullptr);
    ~BackendBridge() override;

    bool isDarkPalette() const { return m_darkPalette; }
    bool isRpcAlive() const;
    QString bottleBin() const { return m_bottleBin; }
    QString screenshotDir() const { return m_screenshotDir; }

    Q_INVOKABLE int call(const QString &method, const QVariantMap &params = QVariantMap());
    Q_INVOKABLE QString pickOpenFile(const QString &title, const QString &dir, const QString &filter);
    Q_INVOKABLE QString pickSaveFile(const QString &title, const QString &dir, const QString &filter);
    Q_INVOKABLE void openFolder(const QString &path);
    Q_INVOKABLE void copyText(const QString &text);
    Q_INVOKABLE bool grabWindowToPng(QQuickWindow *window, const QString &outPath);
    Q_INVOKABLE void quitApp(int exitCode = 0);
    Q_INVOKABLE QString humanSize(double nbytes) const;

signals:
    void rpcFinished(int id, const QVariant &result, const QString &error);
    void logReceived(const QString &message);
    void rpcAliveChanged();

private slots:
    void onReadyReadStdout();
    void onReadyReadStderr();
    void onProcessFinished(int exitCode, QProcess::ExitStatus status);

private:
    QString findBottleBin() const;
    void ensureProcess();

    bool m_darkPalette = true;
    QString m_screenshotDir;
    QString m_bottleBin;
    QProcess *m_proc = nullptr;
    QByteArray m_stdoutBuf;
    int m_nextId = 1;
    bool m_shuttingDown = false;
};
