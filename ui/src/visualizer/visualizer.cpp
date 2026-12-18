#include <QVBoxLayout>
#include <QLabel>

#include "visualizer.h"
#include "doc.h"

Visualizer::Visualizer(QWidget* parent, Doc* doc)
    : QWidget(parent)
    , m_doc(doc)
    , m_label(new QLabel(this)) {
        m_label->setAlignment(Qt::AlignCenter);

        QVBoxLayout *layout = new QVBoxLayout(this);
        layout->addWidget(m_label);

        connect(m_doc, SIGNAL(fixtureAdded(quint32)), this, SLOT(slotUpdateFixturesCount()));
        connect(m_doc,SIGNAL(fixtureRemoved(quint32)), this, SLOT(slotUpdateFixturesCount()));
        connect(m_doc, SIGNAL(cleared()), this, SLOT(slotUpdateFixturesCount()));

        slotUpdateFixturesCount();
}

void Visualizer::slotUpdateFixturesCount(){
    m_label->setText(QString("Fixture Count: %1").arg(m_doc->fixturesCount()));
}