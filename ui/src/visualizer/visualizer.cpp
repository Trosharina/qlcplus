#include <QVBoxLayout>
#include <QLabel>

#include "visualizer.h"
#include "doc.h"

Visualizer::Visualizer(QWidget* parent, Doc* doc)
    : QWidget(parent)
    , m_doc(doc){
        QLabel* label = new QLabel(this);
        label->setAlignment(Qt::AlignCenter);
        label->setText(QString("Fixture Count: %1").arg(m_doc->fixturesCount()));

        QVBoxLayout *layout = new QVBoxLayout(this);
        layout->addWidget(label);
}