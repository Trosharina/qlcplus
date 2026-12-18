#include <QVBoxLayout>
#include <QQuickView>
#include <QQuickItem>
#include <QSGRendererInterface>
#include <QSurfaceFormat>
#include <QDir>
#include <QUrl>
#include <QVariantMap>
#include <QTimer>

#include "visualizer.h"
#include "doc.h"
#include "qlcconfig.h"
#include "qlcfile.h"
#include "fixture.h"

static QString meshForType(QLCFixtureDef::FixtureType type)
{
    switch (type)
    {
        case QLCFixtureDef::MovingHead:     return "fixtures/moving_head.dae";
        case QLCFixtureDef::ColorChanger:
        case QLCFixtureDef::Dimmer:         return "fixtures/par.dae";
        case QLCFixtureDef::Scanner:        return "fixtures/scanner.dae";
        case QLCFixtureDef::Strobe:         return "fixtures/strobe.dae";
        case QLCFixtureDef::Hazer:          return "fixtures/hazer.dae";
        case QLCFixtureDef::Smoke:          return "fixtures/smoke.dae";
        default:                            return "";
    }
}

static bool hasBeam(QLCFixtureDef::FixtureType type)
{
    return type == QLCFixtureDef::MovingHead || type == QLCFixtureDef::Scanner ||
           type == QLCFixtureDef::ColorChanger || type == QLCFixtureDef::Dimmer;
}

static bool standsOnFloor(QLCFixtureDef::FixtureType type)
{
    return type == QLCFixtureDef::Hazer || type == QLCFixtureDef::Smoke;
}

Visualizer::Visualizer(QWidget* parent, Doc* doc)
    : QWidget(parent)
    , m_doc(doc)
    , m_view(NULL)
    , m_updateTimer(new QTimer(this)) {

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

        QDir meshDir = QLCFile::systemDirectory(MESHESDIR);
        m_view->setInitialProperties({
            {"meshDirectory", QUrl::fromLocalFile(meshDir.absolutePath() + '/')}
        });

        m_view->setSource(QUrl("qrc:/visualizer.qml"));

        QWidget* container = QWidget::createWindowContainer(m_view, this);
        container->setFocusPolicy(Qt::NoFocus);

        QVBoxLayout* layout = new QVBoxLayout(this);
        layout->setContentsMargins(0,0,0,0);
        layout->addWidget(container);

        m_updateTimer->setSingleShot(true);
        m_updateTimer->setInterval(0);
        connect(m_updateTimer, SIGNAL(timeout()), this, SLOT(slotUpdateFixtures()));

        connect(m_doc, SIGNAL(fixtureAdded(quint32)), m_updateTimer, SLOT(start()));
        connect(m_doc, SIGNAL(fixtureRemoved(quint32)), m_updateTimer, SLOT(start()));
        connect(m_doc, SIGNAL(fixtureChanged(quint32)), m_updateTimer, SLOT(start()));
        connect(m_doc, SIGNAL(cleared()), m_updateTimer, SLOT(start()));

        slotUpdateFixtures();
}

void Visualizer::slotUpdateFixtures()
{
    QQuickItem *root = m_view->rootObject();
    if (root == nullptr)
        return;

    // Za svaku fiksturu pravimo mali "karton" sa podacima koje scena treba.
    // Za sada ih ređamo same: po 8 u red, na 1 m razmaka, red iza reda.
    QVariantList list;
    int index = 0;

    foreach (Fixture *fixture, m_doc->fixtures())
    {
        QLCFixtureDef::FixtureType type = fixture->type();
        int row = index / 8;
        int column = index % 8;

        QVariantMap item;
        item["id"] = fixture->id();
        item["name"] = fixture->name();
        item["mesh"] = meshForType(type);
        item["hasBeam"] = hasBeam(type);
        item["x"] = -3.5 + column;
        item["y"] = standsOnFloor(type) ? 0.0 : 3.2;
        item["z"] = -row * 1.5;

        list.append(item);
        index++;
    }

    root->setProperty("fixtures", list);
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