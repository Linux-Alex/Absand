// SPDX-License-Identifier: MPL-2.0

#include "AppBackend.h"

#include "core/ArchiveOutput.h"

#include "models/FilePathListModel.h"
#include "ui/ArchiveBrowserDialog.h"

#include "interfaces/ArchivePluginInterface.h"
#include "interfaces/DestinationPluginInterface.h"
#include "interfaces/SendPluginInterface.h"

#include <QClipboard>
#include <QCoreApplication>

#ifndef ABSAND_VERSION
#define ABSAND_VERSION "0.0.0"
#endif
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QEventLoop>
#include <QFileInfo>
#include <QGuiApplication>
#include <QRandomGenerator>
#include <QUrl>

namespace {

constexpr int PasswordLength = 16;

QString formatSize(qint64 bytes)
{
    if (bytes < 1024) {
        return QStringLiteral("%1 B").arg(bytes);
    }
    if (bytes < 1024 * 1024) {
        return QStringLiteral("%1 KB").arg(bytes / 1024.0, 0, 'f', 1);
    }
    if (bytes < 1024LL * 1024 * 1024) {
        return QStringLiteral("%1 MB").arg(bytes / (1024.0 * 1024.0), 0, 'f', 1);
    }
    return QStringLiteral("%1 GB").arg(bytes / (1024.0 * 1024.0 * 1024.0), 0, 'f', 1);
}

QString fieldTypeName(ConfigField::Type type)
{
    switch (type) {
    case ConfigField::Type::Password:
        return QStringLiteral("password");
    case ConfigField::Type::Integer:
        return QStringLiteral("integer");
    case ConfigField::Type::Bool:
        return QStringLiteral("bool");
    case ConfigField::Type::Choice:
        return QStringLiteral("choice");
    case ConfigField::Type::Multiline:
        return QStringLiteral("multiline");
    case ConfigField::Type::Text:
        break;
    }
    return QStringLiteral("text");
}

QString browseName(ConfigField::Browse browse)
{
    switch (browse) {
    case ConfigField::Browse::Directory:
        return QStringLiteral("directory");
    case ConfigField::Browse::OpenFile:
        return QStringLiteral("openFile");
    case ConfigField::Browse::SaveFile:
        return QStringLiteral("saveFile");
    case ConfigField::Browse::None:
        break;
    }
    return QString();
}

QVariantMap fieldToMap(const ConfigField& field)
{
    QVariantMap map;
    map.insert(QStringLiteral("key"), field.key);
    map.insert(QStringLiteral("label"), field.label);
    map.insert(QStringLiteral("help"), field.help);
    map.insert(QStringLiteral("placeholder"), field.placeholder);
    map.insert(QStringLiteral("type"), fieldTypeName(field.type));
    map.insert(QStringLiteral("browse"), browseName(field.browse));
    map.insert(QStringLiteral("choices"), field.choices);
    map.insert(QStringLiteral("choiceLabels"),
               field.choiceLabels.size() == field.choices.size() ? field.choiceLabels : field.choices);
    map.insert(QStringLiteral("defaultValue"), field.defaultValue);
    map.insert(QStringLiteral("required"), field.isRequired());
    map.insert(QStringLiteral("recipient"), field.isRecipient());
    map.insert(QStringLiteral("advanced"), field.isAdvanced());
    return map;
}

QVariantList schemaToMaps(const ConfigSchema& schema)
{
    QVariantList list;
    for (const ConfigField& field : schema) {
        list.append(fieldToMap(field));
    }
    return list;
}

QString sanitizeBaseName(QString name)
{
    name = name.trimmed();
    const QString forbidden = QStringLiteral("\\/:*?\"<>| ");
    for (const QChar character : forbidden) {
        name.replace(character, QLatin1Char('_'));
    }
    while (name.contains(QStringLiteral("__"))) {
        name.replace(QStringLiteral("__"), QStringLiteral("_"));
    }
    return name.isEmpty() ? QStringLiteral("absand") : name;
}

} // namespace

AppBackend::AppBackend(QObject* parent)
    : QObject(parent)
    , m_inputModel(new FilePathListModel(this))
{
    connect(this, &AppBackend::destinationChanged, this, &AppBackend::destinationTargetChanged);
    connect(this, &AppBackend::channelChanged, this, &AppBackend::channelRecipientChanged);
    m_pluginManager.loadAllPlugins();
    m_archivePlugins = m_pluginManager.archivePlugins();
    m_destinationPlugins = m_pluginManager.destinationPlugins();
    m_sendPlugins = m_pluginManager.sendPlugins();

    // Prefer ZIP, like the classic dialog does.
    for (int index = 0; index < m_archivePlugins.size(); ++index) {
        if (m_archivePlugins.at(index)->defaultExtension().compare(QStringLiteral("zip"),
                                                                  Qt::CaseInsensitive) == 0) {
            m_formatIndex = index;
            break;
        }
    }

    m_destinationFolder = QDir::homePath();
    reloadDestinationPlugins();
    reloadChannels();
    setEncrypt(true);
    generatePassword();
    m_generatedOutputFileName = defaultArchiveName();

    qInfo() << "Qt Quick frontend ready:" << m_archivePlugins.size() << "archive,"
            << m_destinationPlugins.size() << "destination," << m_sendPlugins.size() << "channel plugins";
}

AppBackend::~AppBackend() = default;

// ---------------------------------------------------------------- input files

QAbstractItemModel* AppBackend::inputModel()
{
    return m_inputModel;
}

QStringList AppBackend::files() const
{
    return m_inputModel->paths();
}

int AppBackend::inputCount() const
{
    return m_inputModel->rowCount();
}

QString AppBackend::inputSummary() const
{
    if (inputCount() == 0) {
        return tr("No files selected. Add files or folders to archive.");
    }
    return tr("%n selected", nullptr, inputCount());
}

QString AppBackend::totalSizeText() const
{
    if (inputCount() == 0) {
        return {};
    }
    qint64 total = 0;
    for (const QString& path : files()) {
        const QFileInfo info(path);
        if (!info.isFile()) {
            return {};
        }
        total += info.size();
    }
    return tr("Total size: %1").arg(formatSize(total));
}

void AppBackend::addFiles(const QStringList& paths)
{
    QStringList accepted;
    for (const QString& path : paths) {
        const QFileInfo info(path);
        if (info.exists() && (info.isFile() || info.isDir())) {
            accepted.append(info.absoluteFilePath());
        }
    }

    const int oldCount = inputCount();
    m_inputModel->addPaths(accepted);
    if (oldCount != inputCount()) {
        updateInputs();
    }
}

QString AppBackend::localPath(const QUrl& url) const
{
    return url.toLocalFile();
}

void AppBackend::addLocalUrls(const QList<QUrl>& urls)
{
    QStringList paths;
    for (const QUrl& url : urls) {
        paths.append(localPath(url));
    }
    addFiles(paths);
}

void AppBackend::removeFile(int row)
{
    if (row >= 0 && row < inputCount()) {
        m_inputModel->removeAt(row);
        updateInputs();
    }
}

void AppBackend::clearFiles()
{
    m_inputModel->clear();
    updateInputs();
}

void AppBackend::updateInputs()
{
    m_generatedOutputFileName = defaultArchiveName();
    emit inputChanged();
    emit outputChanged();
}

// ------------------------------------------------------------ archive options

QVariantList AppBackend::formats() const
{
    QVariantList list;
    for (ArchivePluginInterface* plugin : m_archivePlugins) {
        QVariantMap entry;
        entry.insert(QStringLiteral("name"), plugin->name());
        entry.insert(QStringLiteral("extension"), plugin->defaultExtension());
        entry.insert(QStringLiteral("supportsPassword"), plugin->supportsPassword());
        list.append(entry);
    }
    return list;
}

ArchivePluginInterface* AppBackend::currentArchivePlugin() const
{
    if (m_formatIndex < 0 || m_formatIndex >= m_archivePlugins.size()) {
        return nullptr;
    }
    return m_archivePlugins.at(m_formatIndex);
}

int AppBackend::formatIndex() const
{
    return m_formatIndex;
}

void AppBackend::setFormatIndex(int index)
{
    if (index == m_formatIndex || index < 0 || index >= m_archivePlugins.size()) {
        return;
    }

    m_formatIndex = index;
    m_encryptionMethodIndex = 0;
    if (!formatSupportsEncryption() && m_encrypt) {
        m_encrypt = false;
        emit encryptChanged();
    }
    m_generatedOutputFileName = defaultArchiveName();
    emit formatChanged();
    emit outputChanged();
}

void AppBackend::chooseArchiveFormat(int index)
{
    setFormatIndex(index);
}

bool AppBackend::formatSupportsEncryption() const
{
    ArchivePluginInterface* plugin = currentArchivePlugin();
    return plugin && plugin->supportsPassword();
}

QStringList AppBackend::encryptionMethods() const
{
    ArchivePluginInterface* plugin = currentArchivePlugin();
    return plugin ? plugin->availableEncryptionMethods() : QStringList();
}

int AppBackend::encryptionMethodIndex() const
{
    return m_encryptionMethodIndex;
}

void AppBackend::setEncryptionMethodIndex(int index)
{
    if (index == m_encryptionMethodIndex) {
        return;
    }
    m_encryptionMethodIndex = index;
    emit formatChanged();
}

bool AppBackend::encrypt() const
{
    return m_encrypt;
}

void AppBackend::setEncrypt(bool enabled)
{
    const bool effective = enabled && formatSupportsEncryption();
    if (effective == m_encrypt) {
        return;
    }
    m_encrypt = effective;
    emit encryptChanged();
}

QString AppBackend::password() const
{
    return m_password;
}

void AppBackend::setPassword(const QString& password)
{
    if (password == m_password) {
        return;
    }
    m_password = password;
    m_generatedPassword = false;
    emit passwordChanged();
}

QString AppBackend::passwordVisibleText() const
{
    return m_password;
}

void AppBackend::generatePassword()
{
    const QString charset = QStringLiteral("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%");
    QString generated;
    generated.reserve(PasswordLength);
    for (int index = 0; index < PasswordLength; ++index) {
        generated.append(charset.at(QRandomGenerator::system()->bounded(static_cast<int>(charset.size()))));
    }
    m_password = generated;
    m_generatedPassword = true;
    emit passwordChanged();
}

void AppBackend::copyPassword()
{
    if (m_password.isEmpty()) {
        return;
    }
    QGuiApplication::clipboard()->setText(m_password);
    setStatus(tr("Password copied to clipboard."));
}

void AppBackend::copyShareLink()
{
    if (m_resultShareLink.isEmpty()) {
        return;
    }
    QGuiApplication::clipboard()->setText(m_resultShareLink);
    setStatus(tr("Download link copied to clipboard."));
}

void AppBackend::openResultFolder()
{
    if (!m_resultPath.isEmpty()) {
        QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(m_resultPath).absolutePath()));
    }
}

// --------------------------------------------------------------- output paths

QString AppBackend::defaultArchiveName() const
{
    ArchivePluginInterface* plugin = currentArchivePlugin();
    const QString extension = plugin ? plugin->defaultExtension() : QStringLiteral("zip");

    const QStringList paths = files();
    QString base = QStringLiteral("absand");
    if (paths.size() == 1) {
        base = sanitizeBaseName(QFileInfo(paths.first()).completeBaseName());
    }

    const QString timestamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd_hhmmss"));
    return QStringLiteral("%1_%2.%3").arg(base, timestamp, extension);
}

QString AppBackend::outputFileName() const
{
    if (m_outputFileName.isEmpty()) {
        return m_generatedOutputFileName;
    }
    return m_outputFileName;
}

void AppBackend::setOutputFileName(const QString& name)
{
    const QString trimmed = name.trimmed();
    if (trimmed == m_outputFileName) {
        return;
    }
    m_outputFileName = trimmed;
    emit outputChanged();
}

QString AppBackend::destinationFolder() const
{
    return m_destinationFolder;
}

void AppBackend::setDestinationFolder(const QString& folder)
{
    const QString cleaned = folder;
    if (cleaned == m_destinationFolder) {
        return;
    }
    m_destinationFolder = cleaned;

    if (m_destinationKey == QStringLiteral("local_folder") && !cleaned.isEmpty()) {
        persistRecipient(ConfigKind::Destination, m_destinationKey,
                         QStringLiteral("targetFolder"), cleaned);
    }


    emit outputChanged();
    emit destinationChanged();
}

// ------------------------------------------------- destination plugin/profile

DestinationPluginInterface* AppBackend::currentDestination() const
{
    for (DestinationPluginInterface* plugin : m_destinationPlugins) {
        if (plugin->configKey() == m_destinationKey) {
            return plugin;
        }
    }
    return m_destinationPlugins.isEmpty() ? nullptr : m_destinationPlugins.first();
}

void AppBackend::reloadDestinationPlugins()
{
    m_destinationPlugins = m_pluginManager.destinationPlugins();

    // A plain local folder needs no credentials, so it is the default target.
    if (m_destinationKey.isEmpty()) {
        for (DestinationPluginInterface* plugin : m_destinationPlugins) {
            if (plugin->channelName() == QStringLiteral("local_folder")) {
                m_destinationKey = plugin->configKey();
                break;
            }
        }
        if (m_destinationKey.isEmpty() && !m_destinationPlugins.isEmpty()) {
            m_destinationKey = m_destinationPlugins.first()->configKey();
        }
    }

    refreshDestinationProfiles();

    if (DestinationPluginInterface* plugin = currentDestination()) {
        const QVariantMap config = mergedConfig(ConfigKind::Destination, plugin->configKey(),
                                                m_destinationProfile);
        const QString folder = plugin->suggestedLocalSaveFolder(config);
        if (!folder.isEmpty()) {
            m_destinationFolder = folder;
        }
    }

    emit destinationChanged();
    emit outputChanged();
}

QVariantList AppBackend::destinations() const
{
    QVariantList list;
    for (DestinationPluginInterface* plugin : m_destinationPlugins) {
        QVariantMap entry;
        entry.insert(QStringLiteral("name"), plugin->name());
        entry.insert(QStringLiteral("key"), plugin->configKey());
        list.append(entry);
    }
    return list;
}

int AppBackend::destinationIndex() const
{
    return m_destinationPlugins.indexOf(currentDestination());
}

void AppBackend::setDestinationIndex(int index)
{
    if (index < 0 || index >= m_destinationPlugins.size()) {
        return;
    }
    const QString key = m_destinationPlugins.at(index)->configKey();
    if (key == m_destinationKey) {
        return;
    }

    if (destinationHasTarget()) {
        const ConfigSchema schema = currentDestination()->configSchema();
        persistRecipient(ConfigKind::Destination, m_destinationKey,
                         schemaRecipientField(schema)->key, m_destinationTargetOverride);
    }

    m_destinationKey = key;
    m_destinationProfile.clear();
    m_destinationTargetOverride.clear();
    refreshDestinationProfiles();

    if (DestinationPluginInterface* plugin = currentDestination()) {
        const QVariantMap config = mergedConfig(ConfigKind::Destination, plugin->configKey(),
                                                m_destinationProfile);
        const QString folder = plugin->suggestedLocalSaveFolder(config);
        if (!folder.isEmpty()) {
            m_destinationFolder = folder;
        }
    }

    emit destinationChanged();
    emit outputChanged();
}

QString AppBackend::destinationName() const
{
    DestinationPluginInterface* plugin = currentDestination();
    return plugin ? plugin->name() : QString();
}

QString AppBackend::storedProfileName(ConfigKind kind, const QString& key) const
{
    const QString stored = UserConfig::activeProfile(kind, key);
    return stored.isEmpty() ? UserConfig::defaultProfileName() : stored;
}

void AppBackend::refreshDestinationProfiles()
{
    DestinationPluginInterface* plugin = currentDestination();
    if (!plugin) {
        m_destinationProfile.clear();
        return;
    }

    const QStringList names = UserConfig::profileNames(ConfigKind::Destination, plugin->configKey());
    if (!names.contains(m_destinationProfile)) {
        m_destinationProfile = storedProfileName(ConfigKind::Destination, plugin->configKey());
    }
}

QStringList AppBackend::destinationProfiles() const
{
    DestinationPluginInterface* plugin = currentDestination();
    return plugin ? UserConfig::profileNames(ConfigKind::Destination, plugin->configKey())
                  : QStringList();
}

QString AppBackend::destinationProfile() const
{
    return m_destinationProfile;
}

void AppBackend::setDestinationProfile(const QString& name)
{
    DestinationPluginInterface* plugin = currentDestination();
    if (!plugin || name.trimmed().isEmpty() || name == m_destinationProfile) {
        return;
    }

    const ConfigSchema schema = plugin->configSchema();
    if (const ConfigField* target = schemaRecipientField(schema)) {
        persistRecipient(ConfigKind::Destination, plugin->configKey(), target->key,
                         m_destinationTargetOverride);
    }

    m_destinationProfile = name;
    m_destinationTargetOverride.clear();
    UserConfig::setActiveProfile(ConfigKind::Destination, plugin->configKey(), name);

    const QVariantMap config = mergedConfig(ConfigKind::Destination, plugin->configKey(), name);
    const QString folder = plugin->suggestedLocalSaveFolder(config);
    if (!folder.isEmpty()) {
        m_destinationFolder = folder;
    }

    emit destinationChanged();
    emit outputChanged();
}

bool AppBackend::destinationHasTarget() const
{
    DestinationPluginInterface* plugin = currentDestination();
    if (!plugin) {
        return false;
    }

    // A local folder destination *is* the folder the archive is written to, so
    // showing a second target field would only ask the same question twice.
    if (plugin->configKey() == QStringLiteral("local_folder")) {
        return false;
    }

    const ConfigSchema schema = plugin->configSchema();
    return schemaRecipientField(schema) != nullptr;
}

QString AppBackend::destinationTargetLabel() const
{
    DestinationPluginInterface* plugin = currentDestination();
    if (!plugin) {
        return {};
    }
    const ConfigSchema schema = plugin->configSchema();
    const ConfigField* target = schemaRecipientField(schema);
    return target ? target->label : QString();
}

QString AppBackend::destinationTargetPlaceholder() const
{
    DestinationPluginInterface* plugin = currentDestination();
    if (!plugin) {
        return {};
    }
    const ConfigSchema schema = plugin->configSchema();
    const ConfigField* target = schemaRecipientField(schema);
    return target ? target->placeholder : QString();
}

QString AppBackend::destinationTarget() const
{
    if (!m_destinationTargetOverride.isNull()) {
        return m_destinationTargetOverride;
    }

    DestinationPluginInterface* plugin = currentDestination();
    if (!plugin) {
        return {};
    }
    const ConfigSchema schema = plugin->configSchema();
    const ConfigField* target = schemaRecipientField(schema);
    if (!target) {
        return {};
    }
    return mergedConfig(ConfigKind::Destination, plugin->configKey(), m_destinationProfile)
        .value(target->key)
        .toString();
}

void AppBackend::setDestinationTarget(const QString& value)
{
    if (!m_destinationTargetOverride.isNull() && value == m_destinationTargetOverride) {
        return;
    }
    m_destinationTargetOverride = value.isEmpty() ? QStringLiteral("") : value;
    emit destinationTargetChanged();
}

// ------------------------------------------------------ channel and recipient

void AppBackend::reloadChannels()
{
    m_sendPlugins = m_pluginManager.sendPlugins();
    refreshChannelProfiles();
    emit channelChanged();
}

SendPluginInterface* AppBackend::currentChannel() const
{
    if (m_channelIndex < 0 || m_channelIndex >= m_sendPlugins.size()) {
        return nullptr;
    }
    return m_sendPlugins.at(m_channelIndex);
}

QVariantList AppBackend::channels() const
{
    // Entry 0 is "Do not send", so the combo box can stay a plain list.
    QVariantList list;
    QVariantMap none;
    none.insert(QStringLiteral("name"), tr("Share password manually"));
    none.insert(QStringLiteral("key"), QString());
    list.append(none);

    for (SendPluginInterface* plugin : m_sendPlugins) {
        QVariantMap entry;
        entry.insert(QStringLiteral("name"), plugin->name());
        entry.insert(QStringLiteral("key"), plugin->configKey());
        list.append(entry);
    }
    return list;
}

int AppBackend::channelIndex() const
{
    return m_channelIndex < 0 ? 0 : m_channelIndex + 1;
}

void AppBackend::setChannelIndex(int index)
{
    const int target = index <= 0 ? -1 : index - 1;
    if (target == m_channelIndex || target >= m_sendPlugins.size()) {
        return;
    }

    if (SendPluginInterface* previous = currentChannel()) {
        const ConfigSchema schema = previous->configSchema();
        if (const ConfigField* recipient = schemaRecipientField(schema)) {
            persistRecipient(ConfigKind::Send, previous->configKey(), recipient->key,
                             m_channelRecipientOverride);
        }
    }

    m_channelIndex = target;
    m_channelProfile.clear();
    m_channelRecipientOverride.clear();
    refreshChannelProfiles();
    emit channelChanged();
}

QString AppBackend::channelName() const
{
    SendPluginInterface* plugin = currentChannel();
    return plugin ? plugin->name() : tr("Share password manually");
}

QStringList AppBackend::channelProfiles() const
{
    SendPluginInterface* plugin = currentChannel();
    return plugin ? UserConfig::profileNames(ConfigKind::Send, plugin->configKey()) : QStringList();
}

void AppBackend::refreshChannelProfiles()
{
    SendPluginInterface* plugin = currentChannel();
    if (!plugin) {
        m_channelProfile.clear();
        return;
    }

    const QStringList names = UserConfig::profileNames(ConfigKind::Send, plugin->configKey());
    if (!names.contains(m_channelProfile)) {
        m_channelProfile = storedProfileName(ConfigKind::Send, plugin->configKey());
    }
}

QString AppBackend::channelProfile() const
{
    return m_channelProfile;
}

void AppBackend::setChannelProfile(const QString& name)
{
    SendPluginInterface* plugin = currentChannel();
    if (!plugin || name.trimmed().isEmpty() || name == m_channelProfile) {
        return;
    }

    const ConfigSchema schema = plugin->configSchema();
    if (const ConfigField* recipient = schemaRecipientField(schema)) {
        persistRecipient(ConfigKind::Send, plugin->configKey(), recipient->key,
                         m_channelRecipientOverride);
    }

    m_channelProfile = name;
    m_channelRecipientOverride.clear();
    UserConfig::setActiveProfile(ConfigKind::Send, plugin->configKey(), name);
    emit channelChanged();
}

bool AppBackend::channelHasRecipient() const
{
    SendPluginInterface* plugin = currentChannel();
    if (!plugin) {
        return false;
    }
    const ConfigSchema schema = plugin->configSchema();
    return schemaRecipientField(schema) != nullptr;
}

QString AppBackend::channelRecipientLabel() const
{
    SendPluginInterface* plugin = currentChannel();
    if (!plugin) {
        return {};
    }
    const ConfigSchema schema = plugin->configSchema();
    const ConfigField* recipient = schemaRecipientField(schema);
    return recipient ? recipient->label : QString();
}

QString AppBackend::channelRecipientPlaceholder() const
{
    SendPluginInterface* plugin = currentChannel();
    if (!plugin) {
        return {};
    }
    const ConfigSchema schema = plugin->configSchema();
    const ConfigField* recipient = schemaRecipientField(schema);
    return recipient ? recipient->placeholder : QString();
}

QString AppBackend::channelRecipient() const
{
    if (!m_channelRecipientOverride.isNull()) {
        return m_channelRecipientOverride;
    }

    SendPluginInterface* plugin = currentChannel();
    if (!plugin) {
        return {};
    }
    const ConfigSchema schema = plugin->configSchema();
    const ConfigField* recipient = schemaRecipientField(schema);
    if (!recipient) {
        return {};
    }
    return mergedConfig(ConfigKind::Send, plugin->configKey(), m_channelProfile)
        .value(recipient->key)
        .toString();
}

void AppBackend::setChannelRecipient(const QString& value)
{
    if (!m_channelRecipientOverride.isNull() && value == m_channelRecipientOverride) {
        return;
    }
    m_channelRecipientOverride = value.isEmpty() ? QStringLiteral("") : value;
    emit channelRecipientChanged();
}

// ------------------------------------------------------------ config plumbing

QVariantMap AppBackend::mergedConfig(ConfigKind kind, const QString& key,
                                     const QString& profile) const
{
    QVariantMap config;
    const QString name = profile.isEmpty() ? storedProfileName(kind, key) : profile;

    if (kind == ConfigKind::Destination) {
        for (DestinationPluginInterface* plugin : m_destinationPlugins) {
            if (plugin->configKey() == key) {
                config = plugin->defaultConfiguration();
                break;
            }
        }
    } else {
        for (SendPluginInterface* plugin : m_sendPlugins) {
            if (plugin->configKey() == key) {
                config = plugin->defaultConfiguration();
                break;
            }
        }
    }

    const QVariantMap stored = UserConfig::loadProfile(kind, key, name);
    for (auto it = stored.constBegin(); it != stored.constEnd(); ++it) {
        config.insert(it.key(), it.value());
    }
    return config;
}

void AppBackend::persistRecipient(ConfigKind kind, const QString& key, const QString& fieldKey,
                                  const QString& value)
{
    if (value.isNull()) {
        return;
    }

    const QString profile = storedProfileName(kind, key);
    QVariantMap config = UserConfig::loadProfile(kind, key, profile);
    if (config.value(fieldKey).toString() == value) {
        return;
    }
    config.insert(fieldKey, value);
    UserConfig::saveProfile(kind, key, profile, config);
}

// ------------------------------------------------------------------ status

bool AppBackend::busy() const
{
    return m_busy;
}

int AppBackend::progress() const
{
    return m_progress;
}

QString AppBackend::statusText() const
{
    return m_statusText;
}

void AppBackend::setStatus(const QString& text)
{
    if (text == m_statusText) {
        return;
    }
    m_statusText = text;
    emit statusChanged();
}

void AppBackend::setProgress(int value)
{
    const int clamped = qBound(0, value, 100);
    if (clamped == m_progress) {
        return;
    }
    m_progress = clamped;
    emit progressChanged();
}

void AppBackend::setBusy(bool busy)
{
    if (busy == m_busy) {
        return;
    }
    m_busy = busy;
    emit busyChanged();
}

// ------------------------------------------------------------------ result

bool AppBackend::resultVisible() const
{
    return m_resultVisible;
}

QString AppBackend::resultTitle() const
{
    return m_resultTitle;
}

QString AppBackend::resultDetails() const
{
    return m_resultDetails;
}

QString AppBackend::resultProblems() const
{
    return m_resultProblems;
}

QString AppBackend::resultShareLink() const
{
    return m_resultShareLink;
}

bool AppBackend::resultHasPassword() const
{
    return m_resultHasPassword;
}

void AppBackend::dismissResult()
{
    if (!m_resultVisible) {
        return;
    }
    m_resultVisible = false;
    emit resultChanged();

    if (m_resultHasPassword && m_generatedPassword) {
        generatePassword();
    }
}

void AppBackend::openArchiveBrowser()
{
    ArchiveBrowserDialog dialog;
    dialog.exec();
}

void AppBackend::buildResult(bool transferSucceeded,
                             const QString& transferError, bool deliverySucceeded,
                             const QString& deliveryError, const QString& shareLink,
                             const QString& archivePath)
{
    const QFileInfo archiveInfo(archivePath);

    QStringList details;
    details << archiveInfo.absoluteFilePath();
    details << tr("Size: %1").arg(formatSize(archiveInfo.size()));

    QStringList problems;
    if (DestinationPluginInterface* destination = currentDestination()) {
        if (transferSucceeded) {
            if (destination->configKey() != QStringLiteral("local_folder")) {
                details << tr("Transferred with the %1 destination.").arg(destination->name());
            }
        } else {
            problems << tr("Transfer failed — %1").arg(transferError);
        }
    }
    if (!shareLink.isEmpty()) {
        details << tr("Download link: %1").arg(shareLink);
    }

    const bool hasPassword = m_encrypt && !m_password.isEmpty();
    if (hasPassword && currentChannel()) {
        if (deliverySucceeded) {
            if (SendPluginInterface* channel = currentChannel()) {
                details << tr("Password delivered via %1.").arg(channel->name());
            }
        } else if (!transferSucceeded) {
            problems << tr("The password was not sent because the transfer failed.");
        } else {
            problems << tr("Password delivery failed — %1").arg(deliveryError);
        }
    }

    m_resultDetails = details.join(QLatin1Char('\n'));
    m_resultProblems = problems.join(QLatin1Char('\n'));
    m_resultTitle = problems.isEmpty() ? tr("Archive created") : tr("Archive created with problems");
    m_resultShareLink = shareLink;
    m_resultPath = archivePath;
    m_resultHasPassword = hasPassword;
    m_resultVisible = true;
    emit resultChanged();
}

// -------------------------------------------------------------- archive flow

bool AppBackend::startArchive()
{
    if (m_busy) {
        return false;
    }

    const QStringList paths = files();
    if (paths.isEmpty()) {
        setStatus(tr("Select at least one file or folder first."));
        return false;
    }

    ArchivePluginInterface* archivePlugin = currentArchivePlugin();
    if (!archivePlugin) {
        setStatus(tr("No archive plugin is available."));
        return false;
    }

    const bool useEncryption = m_encrypt && archivePlugin->supportsPassword();
    if (useEncryption && m_password.isEmpty()) {
        setStatus(tr("Please set a password for encryption."));
        return false;
    }

    QString folder = m_destinationFolder;
    if (folder.isEmpty()) {
        folder = QDir::homePath();
    }
    QString fileName = outputFileName().trimmed();
    const QString extension = QLatin1Char('.') + archivePlugin->defaultExtension();
    if (fileName == QStringLiteral(".") || fileName == QStringLiteral("..")
        || fileName.contains(QLatin1Char('/')) || fileName.contains(QLatin1Char('\\'))
        || fileName.contains(QLatin1Char(':'))) {
        setStatus(tr("Enter a file name without folder separators."));
        return false;
    }
    if (!fileName.endsWith(extension, Qt::CaseInsensitive)) {
        fileName += extension;
    }
    const QString archivePath = QDir(folder).filePath(fileName);

    DestinationPluginInterface* destination = currentDestination();
    QVariantMap destinationConfig;
    QString targetKey;
    if (destination) {
        destinationConfig = mergedConfig(ConfigKind::Destination, destination->configKey(),
                                         m_destinationProfile);
        const ConfigSchema schema = destination->configSchema();
        if (const ConfigField* target = schemaRecipientField(schema)) {
            targetKey = target->key;
            destinationConfig.insert(targetKey, destination->configKey() == QStringLiteral("local_folder")
                ? QFileInfo(archivePath).absolutePath() : destinationTarget().trimmed());
        }

        QString error;
        if (!destination->validateConfiguration(destinationConfig, &error)) {
            setStatus(tr("%1 is not configured: %2").arg(destination->name(), error));
            return false;
        }
    }

    SendPluginInterface* channel = useEncryption ? currentChannel() : nullptr;
    QVariantMap channelConfig;
    QString recipientKey;
    if (channel) {
        channelConfig = mergedConfig(ConfigKind::Send, channel->configKey(), m_channelProfile);
        const ConfigSchema schema = channel->configSchema();
        if (const ConfigField* recipient = schemaRecipientField(schema)) {
            recipientKey = recipient->key;
            channelConfig.insert(recipientKey, channelRecipient().trimmed());
        }

        QString error;
        if (!channel->validateConfiguration(channelConfig, &error)) {
            setStatus(tr("%1 is not configured: %2").arg(channel->name(), error));
            return false;
        }
    }

    setBusy(true);
    setProgress(0);
    setStatus(tr("Creating the archive..."));

    const QString creationError = ArchiveOutput::create(*archivePlugin,
        paths, archivePath, useEncryption ? m_password : QString(),
        [this](int value) {
            setProgress(value);
            QCoreApplication::processEvents(QEventLoop::ExcludeUserInputEvents);
        });

    if (!creationError.isEmpty()) {
        setBusy(false);
        setProgress(0);
        setStatus(creationError);
        return false;
    }

    QString transferError;
    QString shareLink;
    bool transferSucceeded = true;
    if (destination) {
        setStatus(tr("Transferring with the %1 destination...").arg(destination->name()));
        QCoreApplication::processEvents(QEventLoop::ExcludeUserInputEvents);
        if (!targetKey.isEmpty()) {
            persistRecipient(ConfigKind::Destination, destination->configKey(), targetKey,
                             destinationConfig.value(targetKey).toString());
        }

        transferSucceeded = destination->transferArchive(
            archivePath, destinationConfig,
            [&transferError, &shareLink](bool, const QString& text, const QString& link) {
                transferError = text;
                shareLink = link;
            });
        if (!transferSucceeded && transferError.isEmpty()) {
            transferError = tr("%1: the transfer step failed.").arg(destination->name());
        }
    }

    QString deliveryError;
    bool deliverySucceeded = !channel;
    if (channel && transferSucceeded) {
        setStatus(tr("Delivering the password with %1...").arg(channel->name()));
        QCoreApplication::processEvents(QEventLoop::ExcludeUserInputEvents);
        if (!recipientKey.isEmpty()) {
            persistRecipient(ConfigKind::Send, channel->configKey(), recipientKey,
                             channelConfig.value(recipientKey).toString());
        }

        channelConfig.insert(QStringLiteral("shareLink"), shareLink);
        channel->send(m_password, channelConfig,
                      [&deliverySucceeded, &deliveryError](bool ok, const QString& text) {
            deliverySucceeded = ok;
            deliveryError = text;
        });
        if (!deliverySucceeded && deliveryError.isEmpty()) {
            deliveryError = tr("%1: the password could not be delivered.").arg(channel->name());
        }
    }

    setBusy(false);
    setProgress(0);
    setStatus(QString());
    buildResult(transferSucceeded, transferError, deliverySucceeded, deliveryError,
                shareLink, archivePath);
    return true;
}

// -------------------------------------------------------- plugin settings

QVariantList AppBackend::pluginSettings(bool sendMode)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    QVariantList result;

    auto addPlugin = [&](const QString& name, const QString& key, const ConfigSchema& schema,
                         const QVariantMap& defaults, bool requiresConfiguration) {
        const QStringList profiles = UserConfig::profileNames(kind, key);
        const QString active = storedProfileName(kind, key);

        QVariantList profileList;
        for (const QString& profile : profiles) {
            profileList.append(profile);
        }

        QVariantMap entry;
        entry.insert(QStringLiteral("name"), name);
        entry.insert(QStringLiteral("key"), key);
        entry.insert(QStringLiteral("requiresConfiguration"), requiresConfiguration);
        entry.insert(QStringLiteral("schema"), schemaToMaps(schema));
        entry.insert(QStringLiteral("profiles"), profileList);
        entry.insert(QStringLiteral("activeProfile"), active);
        entry.insert(QStringLiteral("values"), profileValues(sendMode, key, active));
        entry.insert(QStringLiteral("defaults"), defaults);
        result.append(entry);
    };

    if (sendMode) {
        for (SendPluginInterface* plugin : m_sendPlugins) {
            if (!plugin->requiresConfiguration()) {
                continue;
            }
            addPlugin(plugin->name(), plugin->configKey(), plugin->configSchema(),
                      plugin->defaultConfiguration(), true);
        }
    } else {
        for (DestinationPluginInterface* plugin : m_destinationPlugins) {
            if (!plugin->requiresConfiguration()) {
                continue;
            }
            addPlugin(plugin->name(), plugin->configKey(), plugin->configSchema(),
                      plugin->defaultConfiguration(), true);
        }
    }

    return result;
}

QVariantMap AppBackend::profileValues(bool sendMode, const QString& key, const QString& profile)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    QVariantMap values = mergedConfig(kind, key, profile);
    const QString name = profile.isEmpty() ? storedProfileName(kind, key) : profile;
    if (sendMode && currentChannel() && currentChannel()->configKey() == key
        && name == m_channelProfile && !m_channelRecipientOverride.isNull()) {
        const ConfigSchema schema = currentChannel()->configSchema();
        if (const ConfigField* recipient = schemaRecipientField(schema)) {
            values.insert(recipient->key, m_channelRecipientOverride);
        }
    } else if (!sendMode && currentDestination() && m_destinationKey == key
               && name == m_destinationProfile && !m_destinationTargetOverride.isNull()) {
        const ConfigSchema schema = currentDestination()->configSchema();
        if (const ConfigField* target = schemaRecipientField(schema)) {
            values.insert(target->key, m_destinationTargetOverride);
        }
    }
    return values;
}

QString AppBackend::saveProfileValues(bool sendMode, const QString& key, const QString& profile,
                                      const QVariantMap& values)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    const QString name = profile.isEmpty() ? storedProfileName(kind, key) : profile;

    QVariantMap defaults;
    QVariantMap merged = values;
    std::function<bool(const QVariantMap&, QString*)> validate;

    if (sendMode) {
        for (SendPluginInterface* plugin : m_sendPlugins) {
            if (plugin->configKey() != key) {
                continue;
            }
            defaults = plugin->defaultConfiguration();
            validate = [plugin](const QVariantMap& config, QString* error) {
                return plugin->validateConfiguration(config, error);
            };
            break;
        }
    } else {
        for (DestinationPluginInterface* plugin : m_destinationPlugins) {
            if (plugin->configKey() != key) {
                continue;
            }
            defaults = plugin->defaultConfiguration();
            validate = [plugin](const QVariantMap& config, QString* error) {
                return plugin->validateConfiguration(config, error);
            };
            break;
        }
    }

    for (auto it = defaults.constBegin(); it != defaults.constEnd(); ++it) {
        if (!merged.contains(it.key())) {
            merged.insert(it.key(), it.value());
        }
    }

    // A profile that only carries a recipient is incomplete by design.
    bool incomplete = true;
    QVariantMap candidate = merged;
    QVariantMap reference = defaults;
    const ConfigSchema schema = [&]() -> ConfigSchema {
        if (sendMode) {
            for (SendPluginInterface* plugin : m_sendPlugins) {
                if (plugin->configKey() == key) {
                    return plugin->configSchema();
                }
            }
        } else {
            for (DestinationPluginInterface* plugin : m_destinationPlugins) {
                if (plugin->configKey() == key) {
                    return plugin->configSchema();
                }
            }
        }
        return {};
    }();
    for (const ConfigField& field : schema) {
        if (field.isRecipient()) {
            candidate.remove(field.key);
            reference.remove(field.key);
        }
    }
    incomplete = candidate == reference;

    if (!incomplete && validate) {
        QString error;
        if (!validate(merged, &error)) {
            return error;
        }
    }

    UserConfig::saveProfile(kind, key, name, merged);
    syncActiveProfile(sendMode, key);
    return QString();
}

QString AppBackend::createProfile(bool sendMode, const QString& key, const QString& name,
                                  const QString& copyFrom)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) {
        return tr("Please enter a profile name.");
    }
    if (UserConfig::profileNames(kind, key).contains(trimmed)) {
        return tr("A profile named \"%1\" already exists.").arg(trimmed);
    }

    const QVariantMap values = profileValues(sendMode, key, copyFrom);

    // Keep an edited recipient on the profile it came from before switching.
    if (sendMode && currentChannel() && currentChannel()->configKey() == key) {
        const ConfigSchema schema = currentChannel()->configSchema();
        if (const ConfigField* recipient = schemaRecipientField(schema)) {
            persistRecipient(kind, key, recipient->key, m_channelRecipientOverride);
        }
    } else if (!sendMode && key == m_destinationKey) {
        const ConfigSchema schema = currentDestination()->configSchema();
        if (const ConfigField* target = schemaRecipientField(schema)) {
            persistRecipient(kind, key, target->key, m_destinationTargetOverride);
        }
    }

    UserConfig::saveProfile(kind, key, trimmed, values);
    syncActiveProfile(sendMode, key);
    return QString();
}

QString AppBackend::renameProfile(bool sendMode, const QString& key, const QString& from,
                                  const QString& to)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    const QString trimmed = to.trimmed();
    if (trimmed.isEmpty()) {
        return tr("Please enter a profile name.");
    }
    if (trimmed == from) {
        return QString();
    }
    if (UserConfig::profileNames(kind, key).contains(trimmed)) {
        return tr("A profile named \"%1\" already exists.").arg(trimmed);
    }

    UserConfig::renameProfile(kind, key, from, trimmed);
    syncActiveProfile(sendMode, key);
    return QString();
}

QString AppBackend::deleteProfile(bool sendMode, const QString& key, const QString& name)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    if (UserConfig::profileNames(kind, key).size() <= 1) {
        return tr("At least one profile has to stay.");
    }

    UserConfig::deleteProfile(kind, key, name);
    syncActiveProfile(sendMode, key);
    return QString();
}

void AppBackend::selectProfile(bool sendMode, const QString& key, const QString& name)
{
    const ConfigKind kind = sendMode ? ConfigKind::Send : ConfigKind::Destination;
    if (sendMode && currentChannel() && currentChannel()->configKey() == key) {
        setChannelProfile(name);
    } else if (!sendMode && key == m_destinationKey) {
        setDestinationProfile(name);
    } else {
        UserConfig::setActiveProfile(kind, key, name);
    }
}

void AppBackend::syncActiveProfile(bool sendMode, const QString& key)
{
    if (sendMode && currentChannel() && currentChannel()->configKey() == key) {
        m_channelProfile = storedProfileName(ConfigKind::Send, key);
        m_channelRecipientOverride.clear();
        emit channelChanged();
    } else if (!sendMode && key == m_destinationKey) {
        m_destinationProfile = storedProfileName(ConfigKind::Destination, key);
        m_destinationTargetOverride.clear();
        const QString folder = currentDestination()->suggestedLocalSaveFolder(
            mergedConfig(ConfigKind::Destination, key, m_destinationProfile));
        if (!folder.isEmpty()) {
            m_destinationFolder = folder;
            emit outputChanged();
        }
        emit destinationChanged();
    }
}

// ------------------------------------------------------------------ language

QString AppBackend::applicationVersion() const
{
    // ABSAND_VERSION is a string literal defined by the build.
    const QString version = QCoreApplication::applicationVersion();
    return version.isEmpty() ? QString::fromLatin1(ABSAND_VERSION) : version;
}

QStringList AppBackend::languages() const
{
    QStringList names;
    for (const auto& language : UserConfig::supportedLanguages()) {
        names.append(language.second);
    }
    return names;
}

int AppBackend::languageIndex() const
{
    const QString locale = UserConfig::language();
    const auto languages = UserConfig::supportedLanguages();
    for (int index = 0; index < languages.size(); ++index) {
        if (languages.at(index).first == locale) {
            return index;
        }
    }
    return 0;
}

void AppBackend::setLanguageIndex(int index)
{
    const auto languages = UserConfig::supportedLanguages();
    if (index < 0 || index >= languages.size() || index == languageIndex()) {
        return;
    }
    UserConfig::saveLanguage(languages.at(index).first);
    emit languageChanged();
    emit inputChanged();
    emit formatChanged();
    emit destinationChanged();
    emit channelChanged();
}
