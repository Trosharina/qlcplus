#ifndef VISUALIZER_H
#define VISUALIZER_H

#include <QWidget>

class Doc;

class Visualizer final : public QWidget {
    Q_OBJECT
public:
    Visualizer(QWidget* parent, Doc* doc);
private:
    Doc* m_doc;
};

#endif