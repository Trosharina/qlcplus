#ifndef VISUALIZER_H
#define VISUALIZER_H

#include <QWidget>
#include <QByteArray>
#include <QHash>

class QQuickView;
class Doc;
class Fixture;
class QTimer;

class Visualizer final : public QWidget {
    Q_OBJECT
public:
    Visualizer(QWidget* parent, Doc* doc);
protected:
    void showEvent(QShowEvent* event) override;
    void hideEvent(QHideEvent* event) override;
    void keyPressEvent(QKeyEvent* event) override;
private slots:
    void slotUpdateFixtures();
    void slotUniverseWritten(quint32 universe, const QByteArray &data);
    void slotFixtureMoved(int fixtureId, double x, double y, double z);
    void slotFixtureRotated(int fixtureId, double x, double y, double z);

    void slotObjectAdded(QString resource, double y, double rotationY);
    void slotObjectChanged(int objectId, double x, double y, double z,
                           double rx, double ry, double rz);
    void slotObjectRemoved(int objectId);
private:
    Doc* m_doc;
    QQuickView* m_view;
    QTimer* m_updateTimer;
    QHash<quint32, int> m_fixtureIndex;
    QHash<quint32, QByteArray> m_universeData;
    QHash<quint32, QByteArray> m_lastValues;

    void setSceneActive(bool active);
    void updateFixtureValues(Fixture *fixture, bool force);
    void refreshAllValues();
};

#endif