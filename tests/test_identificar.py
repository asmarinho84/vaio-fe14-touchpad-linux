import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from identificar import classify  # noqa: E402

L, R, M = 272, 273, 274


class Classificacao(unittest.TestCase):
    def test_caso_do_problema(self):
        self.assertEqual(classify(True, True, (L, False), (R, False)), "compativel")

    def test_nao_clickpad(self):
        self.assertEqual(classify(False, True, None, None), "nao_clickpad")

    def test_clickpad_real(self):
        self.assertEqual(classify(True, True, (L, True), (L, True)), "clickpad_real")
        self.assertEqual(classify(True, True, (L, False), (L, False)), "clickpad_real")
        self.assertEqual(classify(True, True, (L, False), (R, True)), "clickpad_real")

    def test_codigos_trocados(self):
        self.assertEqual(classify(True, True, (R, False), (M, False)), "codigos_trocados")

    def test_sem_sinal(self):
        self.assertEqual(classify(True, True, (L, False), None), "sem_sinal")

    def test_sem_btn_right(self):
        self.assertEqual(classify(True, False, (L, False), (R, False)), "sem_btn_right")


if __name__ == "__main__":
    unittest.main()
