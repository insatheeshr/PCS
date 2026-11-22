import unittest

from cryptography.fernet import Fernet

from app.core import security


class SecurityTests(unittest.TestCase):
    def test_password_hash(self):
        stored = security.hash_password("s3cret-pass")
        self.assertTrue(security.verify_password("s3cret-pass", stored))
        self.assertFalse(security.verify_password("wrong", stored))
        self.assertNotIn("s3cret", stored)
        self.assertFalse(security.verify_password("x", "garbage"))

    def test_token_roundtrip(self):
        token = security.create_token("secret", 7, "staff")
        claims = security.decode_token("secret", token)
        self.assertEqual((claims["sub"], claims["role"]), ("7", "staff"))

    def test_secret_box(self):
        box = security.SecretBox(Fernet.generate_key().decode())
        token = box.encrypt("Az6kkcjk46u7")
        self.assertNotEqual(token, "Az6kkcjk46u7")
        self.assertEqual(box.decrypt(token), "Az6kkcjk46u7")

    def test_temporary_password(self):
        self.assertEqual(len(security.temporary_password()), 10)


if __name__ == "__main__":
    unittest.main()
