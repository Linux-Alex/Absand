// SPDX-License-Identifier: MPL-2.0

#ifndef ARCHIVEOUTPUT_H
#define ARCHIVEOUTPUT_H

#include "interfaces/ArchivePluginInterface.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>

namespace ArchiveOutput {

inline QString create(ArchivePluginInterface& plugin, const QStringList& paths,
                      const QString& outputPath, const QString& password,
                      const std::function<void(int)>& progress)
{
    const QFileInfo output(outputPath);
    const auto alreadyExists = [&outputPath] {
        return QCoreApplication::translate("ArchiveOutput",
            "A file already exists at %1. Choose another archive name.").arg(outputPath);
    };
    if (output.exists() || output.isSymLink()) {
        return alreadyExists();
    }

    // Resolve the nearest existing parent before creating anything. Staging
    // inside an input folder would make the archive include its own output.
    QFileInfo parent(output.absolutePath());
    while (!parent.exists() && !parent.isRoot()) {
        parent.setFile(parent.absolutePath());
    }
    const QDir resolvedParent(parent.canonicalFilePath());
    for (const QString& path : paths) {
        const QFileInfo input(path);
        if (!input.exists()) {
            return QCoreApplication::translate("ArchiveOutput",
                "The input no longer exists: %1").arg(path);
        }
        if (input.isDir()) {
            const QString relative = QDir(input.canonicalFilePath())
                .relativeFilePath(resolvedParent.absolutePath());
            if (!QDir::isAbsolutePath(relative) && relative != QStringLiteral("..")
                && !relative.startsWith(QStringLiteral("../"))) {
                return QCoreApplication::translate("ArchiveOutput",
                    "Choose a save folder outside the folders you are archiving.");
            }
        }
    }

    if (!QDir().mkpath(output.absolutePath())) {
        return QCoreApplication::translate("ArchiveOutput",
            "Could not create the save folder %1.").arg(output.absolutePath());
    }

    QTemporaryDir staging(QDir(output.absolutePath()).filePath(QStringLiteral(".absand-XXXXXX")));
    if (!staging.isValid()) {
        return QCoreApplication::translate("ArchiveOutput",
            "Could not write to the save folder %1.").arg(output.absolutePath());
    }

    const QString stagedPath = staging.filePath(output.fileName());
    if (!plugin.createArchive(paths, stagedPath, password, progress)) {
        return QCoreApplication::translate("ArchiveOutput",
            "The archive could not be created. Check that the input files are readable.");
    }
    if (!QFile::rename(stagedPath, output.absoluteFilePath())) {
        if (QFileInfo::exists(outputPath) || QFileInfo(outputPath).isSymLink()) {
            return alreadyExists();
        }
        return QCoreApplication::translate("ArchiveOutput",
            "Could not save the archive to %1.").arg(outputPath);
    }
    return {};
}

} // namespace ArchiveOutput

#endif
