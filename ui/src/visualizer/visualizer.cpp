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
#include "inputoutputmap.h"
#include "qlccapability.h"
#include "qlcfixturemode.h"
#include "qlcphysical.h"
#include "qlcchannel.h"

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
        m_fixtureIndex[fixture->id()] = index;
        index++;
    }

    root->setProperty("fixtures", list);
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