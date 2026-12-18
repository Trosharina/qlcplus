#include <QVBoxLayout>
#include <QQuickView>
#include <QQuickItem>
#include <QSGRendererInterface>
#include <QSurfaceFormat>

#include "visualizer.h"
#include "doc.h"

Visualizer::Visualizer(QWidget* parent, Doc* doc)
    : QWidget(parent)
    , m_doc(doc)
    , m_view(NULL) {

        QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
        qputenv("QT3D_RENDERER", "opengl");

        m_view = new QQuickView();

        QSurfaceFormat format = m_view->format();
        format.setVersion(3,3);
        format.setProfile(QSurfaceFormat::CoreProfile);
        format.setDepthBufferSize(24);
        m_view->setFormat(format);

        m_view->setResizeMode(QQuickView::SizeRootObjectToView);

        m_view->setFlag(Qt::WindowDoesNotAcceptFocus);

        m_view->setSource(QUrl("qrc:/visualizer.qml"));

        QWidget* container = QWidget::createWindowContainer(m_view, this);
        container->setFocusPolicy(Qt::NoFocus);

        QVBoxLayout* layout = new QVBoxLayout(this);
        layout->setContentsMargins(0,0,0,0);
        layout->addWidget(container);

        connect(m_doc, SIGNAL(fixtureAdded(quint32)), this, SLOT(slotUpdateFixturesCount()));
        connect(m_doc,SIGNAL(fixtureRemoved(quint32)), this, SLOT(slotUpdateFixturesCount()));
        connect(m_doc, SIGNAL(cleared()), this, SLOT(slotUpdateFixturesCount()));

        slotUpdateFixturesCount();
}

void Visualizer::slotUpdateFixturesCount(){
    QQuickItem* root = m_view->rootObject();
    if (root != nullptr)
        root->setProperty("fixtureCount", m_doc->fixturesCount());
}

void Visualizer::showEvent(QShowEvent* event){
    setSceneActive(true);
    QWidget::showEvent(event);
}

void Visualizer::hideEvent(QHideEvent* event){
    setSceneActive(false);
    QWidget::hideEvent(event);
}

void Visualizer::setSceneActive(bool active){
    QQuickItem* root = m_view->rootObject();
    if (root != nullptr){
        root->setProperty("active", active);
    }
}