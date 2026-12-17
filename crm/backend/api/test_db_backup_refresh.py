"""Unit and integration tests for Database Backup and Refresh commands (KAN-140)."""
import os
import shutil
import sqlite3
import tempfile
from io import StringIO
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import TestCase, override_settings

from api.models import Shop, Order


class DatabaseBackupRefreshTests(TestCase):
    def setUp(self):
        self.temp_dir = tempfile.mkdtemp()
        self.shop = Shop.objects.create(name='Backup Test Shop', slug='backup-test')
        self.order = Order.objects.create(
            shop=self.shop,
            customer_name='Backup Customer',
            customer_phone='9998887776',
            order_number='BACK-00001'
        )

    def tearDown(self):
        shutil.rmtree(self.temp_dir, ignore_errors=True)

    def _file_db(self):
        """Point both commands at a scratch SQLite file holding one order.

        The real use is a file DB; the in-memory test DB cannot be restored into
        while TestCase holds its transaction open (sqlite's backup waits forever).
        """
        db = Path(self.temp_dir) / 'db.sqlite3'
        with sqlite3.connect(db) as conn:
            conn.execute('CREATE TABLE orders (number TEXT)')
            conn.execute("INSERT INTO orders VALUES ('BACK-00001')")
        fake = SimpleNamespace(BASE_DIR=Path(self.temp_dir),
                               DATABASES={'default': {'ENGINE': 'django.db.backends.sqlite3', 'NAME': str(db)}})
        for module in ('backup_local_db', 'refresh_local_db'):
            patcher = mock.patch(f'api.management.commands.{module}.settings', fake)
            patcher.start()
            self.addCleanup(patcher.stop)
        return db

    @staticmethod
    def _numbers(db):
        with sqlite3.connect(db) as conn:
            return [r[0] for r in conn.execute('SELECT number FROM orders')]

    def test_backup_and_refresh_workflow(self):
        """backup_local_db copies the database; refresh_local_db restores it, keeping a safety copy."""
        db = self._file_db()
        out = Path(self.temp_dir) / 'backups'
        call_command('backup_local_db', output_dir=str(out), retention_days=1, stdout=StringIO())
        backups = list(out.glob('backup_sqlite_*.db'))
        self.assertEqual(len(backups), 1)
        self.assertEqual(self._numbers(backups[0]), ['BACK-00001'])

        with sqlite3.connect(db) as conn:  # data lost after the backup
            conn.execute('DELETE FROM orders')
        call_command('refresh_local_db', backup_dir=str(out), stdout=StringIO())  # latest backup
        self.assertEqual(self._numbers(db), ['BACK-00001'])
        self.assertEqual(self._numbers(db.with_name('db.sqlite3.pre_refresh')), [])

    def test_backup_prunes_files_older_than_the_retention(self):
        self._file_db()
        out = Path(self.temp_dir) / 'backups'
        out.mkdir()
        old = out / 'backup_sqlite_20200101_000000.db'
        old.write_bytes(b'x')
        os.utime(old, (0, 0))
        keep = out / 'notes.txt'  # not a backup: never touched
        keep.write_text('x')
        os.utime(keep, (0, 0))
        call_command('backup_local_db', output_dir=str(out), retention_days=7, stdout=StringIO())
        self.assertFalse(old.exists())
        self.assertTrue(keep.exists())
        self.assertEqual(len(list(out.glob('backup_sqlite_*.db'))), 1)

    def test_refresh_errors_without_a_backup(self):
        self._file_db()
        empty = Path(self.temp_dir) / 'empty'
        with self.assertRaisesMessage(CommandError, 'Backup directory does not exist'):
            call_command('refresh_local_db', backup_dir=str(empty))
        empty.mkdir()
        with self.assertRaisesMessage(CommandError, 'No backups found'):
            call_command('refresh_local_db', backup_dir=str(empty))
        with self.assertRaisesMessage(CommandError, 'Backup file does not exist'):
            call_command('refresh_local_db', backup_file=str(empty / 'nope.db'))

    def test_export_backup_endpoints(self):
        """Test API endpoints for full backup and section exports."""
        from rest_framework.test import APIClient
        from api.models import Staff, Attendance, SalaryPayment, Customer
        from datetime import date

        staff = Staff.objects.create(shop=self.shop, name='Test Staff', phone='9876543210', monthly_wage=15000)
        Attendance.objects.create(shop=self.shop, staff=staff, date=date(2026, 10, 1), status='PRESENT')
        SalaryPayment.objects.create(shop=self.shop, staff=staff, month=date(2026, 10, 1), amount=5000)
        Customer.objects.create(shop=self.shop, name='Cust One', phone='9876543211')

        client = APIClient()

        # 1. Full backup XLSX
        r_xlsx = client.get(f'/api/backup/export/?export_format=xlsx&shop={self.shop.id}')
        self.assertEqual(r_xlsx.status_code, 200)
        self.assertIn('application/vnd.openxmlformats', r_xlsx['Content-Type'])
        self.assertGreater(len(r_xlsx.content), 0)

        # 2. Full backup JSON
        r_json = client.get(f'/api/backup/export/?export_format=json&shop={self.shop.id}')
        self.assertEqual(r_json.status_code, 200)
        self.assertIn('sections', r_json.data)
        self.assertIn('staff', r_json.data['sections'])
        self.assertIn('orders', r_json.data['sections'])
        self.assertIn('attendance', r_json.data['sections'])
        self.assertIn('payroll', r_json.data['sections'])

        # 3. Section CSV exports
        for sec in ['staff', 'orders', 'attendance', 'payroll', 'customers', 'expenses', 'credits', 'services']:
            r_sec = client.get(f'/api/backup/export/{sec}/?export_format=csv&shop={self.shop.id}')
            self.assertEqual(r_sec.status_code, 200)
            self.assertIn('text/csv', r_sec['Content-Type'])
            self.assertGreater(len(r_sec.content), 0)

        # 4. Section JSON export
        r_sec_json = client.get(f'/api/backup/export/staff/?export_format=json&shop={self.shop.id}')
        self.assertEqual(r_sec_json.status_code, 200)
        self.assertIsInstance(r_sec_json.data, list)
        self.assertTrue(any(s['name'] == 'Test Staff' for s in r_sec_json.data))
