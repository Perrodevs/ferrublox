"""Representative profile checks with synthetic package contents."""

import io
from pathlib import Path
import runpy
import stat
import tempfile
import unittest
import warnings
import zipfile


PROFILE = runpy.run_path(str(Path(__file__).resolve().parents[1] / "privacy_guard_ferrublox.py"))
DIRECTORIES = PROFILE["DIRECTORIES"]
FILES = PROFILE["FILES"]
BETA_FILES = PROFILE["BETA_FILES"]
verify_zip = PROFILE["verify_zip"]
verify_bundle_zip = PROFILE["verify_bundle_zip"]
digest = PROFILE["digest"]


def make_zip(extra=None, replace=None, file_modes=FILES):
    bytes_out = io.BytesIO()
    with zipfile.ZipFile(bytes_out, "w") as archive:
        for path in sorted(DIRECTORIES):
            entry = zipfile.ZipInfo(path + "/")
            entry.create_system = 3
            entry.external_attr = (stat.S_IFDIR | 0o755) << 16
            archive.writestr(entry, b"")
        for path, permissions in file_modes.items():
            entry = zipfile.ZipInfo(path)
            entry.create_system = 3
            mode = stat.S_IFREG | permissions
            if replace and path == replace:
                mode = stat.S_IFLNK | 0o755
            entry.external_attr = mode << 16
            archive.writestr(entry, path.encode())
        if extra:
            entry = zipfile.ZipInfo(extra)
            entry.create_system = 3
            entry.external_attr = (stat.S_IFREG | 0o644) << 16
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                archive.writestr(entry, b"unexpected")
    return bytes_out.getvalue()


def scan_fixture(data, label):
    pass


class FerruBloxPackageProfileTests(unittest.TestCase):
    def test_exact_regular_files(self):
        actual = verify_zip(make_zip(), scan_fixture)
        self.assertEqual(actual, {path: digest(path.encode()) for path in FILES})

    def test_rejects_unexpected_duplicate_and_traversal_entries(self):
        for path in ("FerruBlox.app/.DS_Store", next(iter(FILES)), "../unexpected"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                verify_zip(make_zip(extra=path), scan_fixture)

    def test_rejects_symbolic_link(self):
        with self.assertRaises(ValueError):
            verify_zip(make_zip(replace=next(iter(FILES))), scan_fixture)

    def test_beta_requires_its_own_license_in_addition_to_notices(self):
        with self.assertRaisesRegex(ValueError, "incompleta"):
            verify_zip(make_zip(), scan_fixture, BETA_FILES)
        actual = verify_zip(make_zip(file_modes=BETA_FILES), scan_fixture, BETA_FILES)
        self.assertEqual(actual.keys(), BETA_FILES.keys())

    def test_manifest_binds_both_original_containers(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            image = root / "FerruBlox-0.6.1-alpha-arm64.dmg"
            archive = image.with_suffix(".zip")
            manifest = root / "SHA256SUMS.txt"
            image.write_bytes(b"synthetic image")
            archive.write_bytes(make_zip())
            items = (archive, image)
            manifest.write_text("\n".join(f"{digest(item.read_bytes())}  {item.name}" for item in items) + "\n")
            version, _, _ = verify_bundle_zip(image, archive, manifest, scan_fixture)
            self.assertEqual(version, "0.6.1-alpha")

            archive.write_bytes(make_zip(extra="wrong"))
            with self.assertRaisesRegex(ValueError, "manifiesto"):
                verify_bundle_zip(image, archive, manifest, scan_fixture)
