#ifndef VISUALIZER_H
#define VISUALIZER_H

#include <QWidget>

class QQuickView;
class Doc;

class Visualizer final : public QWidget {
    Q_OBJECT
public:
    Visualizer(QWidget* parent, Doc* doc);
protected:
    void showEvent(QShowEvent* event) override;
    void hideEvent(QHideEvent* event) override;
private slots:
    void slotUpdateFixturesCount();
private:
    Doc* m_doc;
    QQuickView* m_view;

    void setSceneActive(bool active);
};

#endif