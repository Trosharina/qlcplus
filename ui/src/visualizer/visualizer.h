#ifndef VISUALIZER_H
#define VISUALIZER_H

#include <QWidget>

class QQuickView;
class Doc;
class QTimer;

class Visualizer final : public QWidget {
    Q_OBJECT
public:
    Visualizer(QWidget* parent, Doc* doc);
protected:
    void showEvent(QShowEvent* event) override;
    void hideEvent(QHideEvent* event) override;
private slots:
    void slotUpdateFixtures();
private:
    Doc* m_doc;
    QQuickView* m_view;
    QTimer* m_updateTimer;

    void setSceneActive(bool active);
};

#endif