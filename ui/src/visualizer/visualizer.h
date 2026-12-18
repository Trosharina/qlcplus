#ifndef VISUALIZER_H
#define VISUALIZER_H

#include <QWidget>

class QLabel;
class Doc;

class Visualizer final : public QWidget {
    Q_OBJECT
public:
    Visualizer(QWidget* parent, Doc* doc);
private slots:
    void slotUpdateFixturesCount();
private:
    Doc* m_doc;
    QLabel* m_label;
};

#endif