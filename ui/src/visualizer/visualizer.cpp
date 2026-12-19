#include <QVBoxLayout>
#include <QQuickView>
#include <QQuickItem>
#include <QSGRendererInterface>
#include <QSurfaceFormat>
#include <QDir>
#include <QUrl>
#include <QVariantMap>
#include <QTimer>
#include <QKeyEvent>

#include "visualizer.h"
#include "doc.h"
#include "qlcconfig.h"
#include "qlcfile.h"
#include "fixture.h"
#include "inputoutputmap.h"
#include "qlccapability.h"
#include "qlcfixturemode.h"
#include "qlcphysical.h"
#include "qlcchannel.h"
#include "monitorproperties.h"

static const double STAGE_WIDTH = 10.0;
static const double STAGE_DEPTH = 8.0;

static QVector3D toProject(double x, double y, double z)
{
    return QVector3D((x + STAGE_WIDTH / 2) * 1000.0, (z + STAGE_DEPTH / 2) * 1000.0, y * 1000.0);
}

static QVector3D fromProject(QVector3D pos)
{
    return QVector3D(pos.x() / 1000.0 - STAGE_WIDTH / 2, pos.z() / 1000.0, pos.y() / 1000.0 - STAGE_DEPTH / 2);
}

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

static quint32 addObject(MonitorProperties *props, QString resource, QVector3D position, double rotationY)
{
    // The first free ID: one more than the highest existing one
    quint32 id = 0;
    foreach (quint32 existing, props->genericItemsID())
        id = qMax(id, existing + 1);

    props->setItemResource(id, resource);
    props->setItemPosition(id, position);
    props->setItemRotation(id, QVector3D(0, rotationY, 0));
    props->setItemScale(id, QVector3D(1, 1, 1));
    return id;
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

        if (m_view->rootObject() != nullptr)
        {
            connect(m_view->rootObject(), SIGNAL(fixtureMoved(int,double,double,double)),
                    this, SLOT(slotFixtureMoved(int,double,double,double)));
            connect(m_view->rootObject(), SIGNAL(fixtureRotated(int,double,double,double)),
                    this, SLOT(slotFixtureRotated(int,double,double,double)));

            connect(m_view->rootObject(), SIGNAL(objectAdded(QString,double,double)),
                this, SLOT(slotObjectAdded(QString,double,double)));
            connect(m_view->rootObject(), SIGNAL(objectChanged(int,double,double,double,double,double,double)),
                    this, SLOT(slotObjectChanged(int,double,double,double,double,double,double)));
            connect(m_view->rootObject(), SIGNAL(objectRemoved(int)), this, SLOT(slotObjectRemoved(int)));

            // Klik na scenu daje tastaturu ovom tabu, za WASD
            connect(m_view->rootObject(), SIGNAL(sceneClicked()), this, SLOT(setFocus()));
        }
        setFocusPolicy(Qt::ClickFocus);

        connect(m_doc->inputOutputMap(), SIGNAL(universeWritten(quint32,QByteArray)), this, SLOT(slotUniverseWritten(quint32,QByteArray)));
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
    m_fixtureIndex.clear();

    MonitorProperties *props = m_doc->monitorProperties();

    foreach (Fixture *fixture, m_doc->fixtures())
    {
        QLCFixtureDef::FixtureType type = fixture->type();

        // Podrazumevani položaj: po 8 u red, na 1 m razmaka, red iza reda
        double x = -3.5 + (index % 8);
        double y = standsOnFloor(type) ? 0.0 : 3.2;
        double z = -(index / 8) * 1.5;

        QVector3D rotation;
        
        // Ako je položaj sačuvan u projektu, on ima prednost
        if (props->containsFixture(fixture->id()))
        {
            QVector3D pos = props->fixturePosition(fixture->id(), 0, 0);
            x = pos.x() / 1000.0 - STAGE_WIDTH / 2;
            z = pos.y() / 1000.0 - STAGE_DEPTH / 2;

            // 2D Monitor ne zna za visinu, pa tad ostavljamo podrazumevanu
            if (pos.z() != 0)
                y = pos.z() / 1000.0;

            rotation = props->fixtureRotation(fixture->id(), 0, 0);
        }

        QVariantMap item;
        item["id"] = fixture->id();
        item["name"] = fixture->name();
        item["mesh"] = meshForType(type);
        item["hasBeam"] = hasBeam(type);
        item["x"] = x;
        item["y"] = y;
        item["z"] = z;

        item["rx"] = rotation.x();
        item["ry"] = rotation.y();
        item["rz"] = rotation.z();

        list.append(item);
        m_fixtureIndex[fixture->id()] = index;
        index++;
    }

    root->setProperty("fixtures", list);

    
    // Ostali objekti na sceni: ljudi, trussevi, podesti, stalci...
    QVariantList objects;

    foreach (quint32 id, props->genericItemsID())
    {
        QVector3D pos = fromProject(props->itemPosition(id));
        QVector3D rot = props->itemRotation(id);

        QVariantMap item;
        item["id"] = id;
        item["resource"] = props->itemResource(id);
        item["x"] = pos.x();
        item["y"] = pos.y();
        item["z"] = pos.z();
        item["rx"] = rot.x();
        item["ry"] = rot.y();
        item["rz"] = rot.z();

        objects.append(item);
    }

    root->setProperty("objects", objects);
    refreshAllValues();
}
void Visualizer::showEvent(QShowEvent* event){
    setSceneActive(true);
    refreshAllValues();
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
void Visualizer::slotUniverseWritten(quint32 universe, const QByteArray &data)
{
    m_universeData[universe] = data;

    // Dok se tab ne vidi, samo pamtimo podatke. Scenu osvežimo kad se pojavi
    if (isVisible() == false)
        return;

    foreach (Fixture *fixture, m_doc->fixtures())
    {
        if (fixture->universe() == universe)
            updateFixtureValues(fixture, false);
    }
}

void Visualizer::refreshAllValues()
{
    m_lastValues.clear();

    foreach (Fixture *fixture, m_doc->fixtures())
        updateFixtureValues(fixture, true);
}

void Visualizer::updateFixtureValues(Fixture *fixture, bool force)
{
    QQuickItem *root = m_view->rootObject();
    int index = m_fixtureIndex.value(fixture->id(), -1);
    if (root == nullptr || index < 0)
        return;

    // Iz celog univerzuma isečemo samo kanale ove fiksture.
    // Ako izlaza još nije bilo, svi kanali su na nuli.
    QByteArray values = m_universeData.value(fixture->universe()).mid(fixture->address(), fixture->channels());
    if (values.size() < int(fixture->channels()))
        values.append(QByteArray(fixture->channels() - values.size(), 0));

    // Ništa se nije promenilo: ne opterećujemo scenu
    if (force == false && m_lastValues.value(fixture->id()) == values)
        return;
    m_lastValues[fixture->id()] = values;

    // Vrednost kanala 0-255, ili -1 ako fikstura taj kanal nema
    auto value = [&values](quint32 channel) -> int
    {
        if (channel == QLCChannel::invalid() || int(channel) >= values.size())
            return -1;
        return uchar(values.at(channel));
    };

    /* 1. Jačina (dimer) */
    qreal intensity = 1.0;   // fikstura bez dimera je uvek "upaljena"

    if (fixture->type() == QLCFixtureDef::Dimmer)
    {
        // Dimer paket: svi kanali su dimeri, uzimamo najjači
        int strongest = 0;
        for (int i = 0; i < values.size(); i++)
            strongest = qMax(strongest, int(uchar(values.at(i))));
        intensity = strongest / 255.0;
    }
    else
    {
        int dimmer = value(fixture->masterIntensityChannel());
        if (dimmer < 0)
            dimmer = value(fixture->channelNumber(QLCChannel::Intensity, QLCChannel::MSB));
        if (dimmer >= 0)
            intensity = dimmer / 255.0;
    }

    /* 2. Boja: RGB, CMY ili bela */
    QColor color = Qt::white;
    QVector<quint32> rgb = fixture->rgbChannels();
    QVector<quint32> cmy = fixture->cmyChannels();

    if (rgb.size() == 3)
    {
        int white = qMax(0, value(fixture->channelNumber(QLCChannel::White, QLCChannel::MSB)));
        color = QColor(qMin(255, value(rgb[0]) + white),
                       qMin(255, value(rgb[1]) + white),
                       qMin(255, value(rgb[2]) + white));
    }
    else if (cmy.size() == 3)
    {
        // CMY filteri oduzimaju boju od bele lampe
        color = QColor(255 - value(cmy[0]), 255 - value(cmy[1]), 255 - value(cmy[2]));
    }

    /* 3. Ostali kanali: pan, tilt, točak boja, shutter */
    int pan = -1;     // 16 bita: MSB * 256 + LSB
    int tilt = -1;

    for (quint32 i = 0; i < fixture->channels(); i++)
    {
        const QLCChannel *channel = fixture->channel(i);
        if (channel == nullptr)
            continue;

        uchar v = uchar(values.at(i));
        bool msb = (channel->controlByte() == QLCChannel::MSB);

        switch (channel->group())
        {
            case QLCChannel::Pan:
                pan = qMax(pan, 0) + (msb ? v << 8 : v);
            break;

            case QLCChannel::Tilt:
                tilt = qMax(tilt, 0) + (msb ? v << 8 : v);
            break;

            case QLCChannel::Colour:
            {
                // Točak boja: boju čitamo iz definicije fiksture
                QLCCapability *cap = channel->searchCapability(v);
                if (cap != nullptr && cap->presetType() == QLCCapability::SingleColor)
                {
                    QColor wheelColor = cap->resource(0).value<QColor>();
                    if (wheelColor.isValid())
                        color = wheelColor;
                }
            }
            break;

            case QLCChannel::Shutter:
            {
                QLCCapability *cap = channel->searchCapability(v);
                if (cap != nullptr && cap->preset() == QLCCapability::ShutterClose)
                    intensity = 0;
            }
            break;

            default:
            break;
        }
    }

    /* 4. Pan i tilt u stepene, po fizičkim podacima iz definicije */
    QLCPhysical physical;
    if (fixture->fixtureMode() != nullptr)
        physical = fixture->fixtureMode()->physical();

    int panMax = physical.focusPanMax() > 0 ? physical.focusPanMax() : 540;
    int tiltMax = physical.focusTiltMax() > 0 ? physical.focusTiltMax() : 270;

    // Kao u QLC+ 5: tilt na sredini opsega znači "pravo dole"
    qreal panDegrees = pan >= 0 ? panMax * pan / 65535.0 : 0;
    qreal tiltDegrees = tilt >= 0 ? tiltMax / 2.0 - tiltMax * tilt / 65535.0 : 0;

    QMetaObject::invokeMethod(root, "setFixtureValues",
                              Q_ARG(QVariant, index),
                              Q_ARG(QVariant, intensity),
                              Q_ARG(QVariant, color),
                              Q_ARG(QVariant, panDegrees),
                              Q_ARG(QVariant, tiltDegrees));
}

void Visualizer::slotFixtureMoved(int fixtureId, double x, double y, double z)
{
    // Iz metara scene u milimetre projekta (vidi STAGE_WIDTH)
    QVector3D pos((x + STAGE_WIDTH / 2) * 1000.0,
                  (z + STAGE_DEPTH / 2) * 1000.0,
                  y * 1000.0);

    m_doc->monitorProperties()->setFixturePosition(fixtureId, 0, 0, pos);

    // Projekat je izmenjen: QLC+ će pitati da ga sačuvaš
    m_doc->setModified();
}

void Visualizer::slotFixtureRotated(int fixtureId, double x, double y, double z)
{
    m_doc->monitorProperties()->setFixtureRotation(fixtureId, 0, 0, QVector3D(x, y, z));
    m_doc->setModified();
}

void Visualizer::keyPressEvent(QKeyEvent *event)
{
    QQuickItem *root = m_view->rootObject();

    // Bez selektovane fiksture, ili uz Ctrl/Alt (prečice kao Ctrl+S),
    // taster nije naš: prosleđujemo ga dalje
    if (root == nullptr || root->property("hasSelection").toBool() == false ||
        event->modifiers() & (Qt::ControlModifier | Qt::AltModifier))
    {
        QWidget::keyPressEvent(event);
        return;
    }

    // Shift: fini koraci
    bool fine = event->modifiers() & Qt::ShiftModifier;
    double step = fine ? 0.01 : 0.1;   // metri
    double angle = fine ? 1 : 15;      // stepeni

    double dx = 0, dy = 0, dz = 0;
    double rx = 0, ry = 0, rz = 0;

    switch (event->key())
    {
        case Qt::Key_W: dz = -step; break;     // ka zadnjem delu bine
        case Qt::Key_S: dz = step; break;      // ka publici
        case Qt::Key_A: dx = -step; break;     // levo
        case Qt::Key_D: dx = step; break;      // desno
        case Qt::Key_R: dy = step; break;      // gore
        case Qt::Key_F: dy = -step; break;     // dole
        case Qt::Key_Q: ry = angle; break;     // oko vertikalne ose
        case Qt::Key_E: ry = -angle; break;
        case Qt::Key_T: rx = angle; break;     // naginjanje napred-nazad
        case Qt::Key_G: rx = -angle; break;
        case Qt::Key_Z: rz = angle; break;     // naginjanje levo-desno
        case Qt::Key_C: rz = -angle; break;
        case Qt::Key_Escape:
            QMetaObject::invokeMethod(root, "clearSelection");
            return;
        case Qt::Key_Delete:
            QMetaObject::invokeMethod(root, "deleteSelected");
            return;
        default:
            QWidget::keyPressEvent(event);
            return;
    }

    QMetaObject::invokeMethod(root, "nudgeSelected",
                            Q_ARG(QVariant, dx), Q_ARG(QVariant, dy), Q_ARG(QVariant, dz),
                            Q_ARG(QVariant, rx), Q_ARG(QVariant, ry), Q_ARG(QVariant, rz));
}

void Visualizer::slotObjectAdded(QString resource, double y, double rotationY)
{
    MonitorProperties *props = m_doc->monitorProperties();

    // New objects appear in the middle of the stage...
    double z = 0;

    // ...but a new truss goes 1.5 m in front of the frontmost one
    if (resource == "visualizer/truss")
    {
        bool found = false;
        double frontZ = 0;

        foreach (quint32 id, props->genericItemsID())
        {
            if (props->itemResource(id) != resource)
                continue;

            double itemZ = fromProject(props->itemPosition(id)).z();
            frontZ = found ? qMax(frontZ, itemZ) : itemZ;
            found = true;
        }

        // The first truss: the helper trusses (one per row of 8 fixtures)
        // become real trusses, so they can be moved like everything else
        if (found == false)
        {
            int rows = qMax(1, (m_doc->fixturesCount() + 7) / 8);
            for (int row = 0; row < rows; row++)
                addObject(props, resource, toProject(0, y, -row * 1.5), 0);
        }

        z = frontZ + 1.5;
    }

    addObject(props, resource, toProject(0, y, z), rotationY);

    m_doc->setModified();
    m_updateTimer->start();
}

void Visualizer::slotObjectChanged(int objectId, double x, double y, double z,
                                   double rx, double ry, double rz)
{
    MonitorProperties *props = m_doc->monitorProperties();
    props->setItemPosition(objectId, toProject(x, y, z));
    props->setItemRotation(objectId, QVector3D(rx, ry, rz));
    m_doc->setModified();
}

void Visualizer::slotObjectRemoved(int objectId)
{
    m_doc->monitorProperties()->removeItem(objectId);
    m_doc->setModified();
    m_updateTimer->start();
}