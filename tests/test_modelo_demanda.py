"""Pruebas unitarias para el módulo de regresión de demanda."""

from pathlib import Path
import unittest

import pandas as pd

from utils.modelo_demanda import (
    COLUMNAS_MODELO,
    EscenarioDemanda,
    entrenar_modelo_demanda,
    formatear_resumen_ols,
    generar_curva_precio,
    interpretar_coeficientes,
    obtener_catalogo_productos,
    predecir_demanda,
    validar_dataset,
)

RUTA_CSV = Path(__file__).resolve().parent.parent / "datos_modelo_a_ferreteria.csv"


class TestModeloDemanda(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.df_csv = pd.read_csv(RUTA_CSV)
        cls.resultado = entrenar_modelo_demanda(cls.df_csv)

    def test_paridad_metricas_globales_notebook(self):
        self.assertEqual(self.resultado.n_obs, 320)
        self.assertAlmostEqual(self.resultado.r2, 0.974, places=3)
        self.assertAlmostEqual(self.resultado.adj_r2, 0.973, places=3)
        self.assertAlmostEqual(self.resultado.f_stat, 1150.0, delta=1.0)
        self.assertAlmostEqual(self.resultado.durbin_watson, 1.977, places=3)
        self.assertAlmostEqual(self.resultado.jarque_bera, 5.641, places=3)
        self.assertAlmostEqual(self.resultado.factor_duan, 1.028027, places=5)
        self.assertEqual(self.resultado.categoria_referencia, "Construcción")
        self.assertEqual(self.resultado.local_referencia, "1")

    def test_paridad_coeficientes_y_vif(self):
        coefs = self.resultado.df_coeficientes.set_index("variable")["coef"].to_dict()
        esperados = {
            "const": 10.6082,
            "x_margen_relativo": 0.5640,
            "x_num_presentaciones": 0.1398,
            "x_num_distribuidores": 0.0919,
            "categoria_producto_Eléctricos": -0.2534,
            "categoria_producto_Herramientas": -0.6786,
            "categoria_producto_Pinturas": -0.1744,
            "categoria_producto_Plomería": -0.2191,
            "id_local_2": -0.2209,
            "log_precio": -1.0477,
            "log_stock": 0.3188,
        }
        for var, val in esperados.items():
            self.assertAlmostEqual(coefs[var], val, places=4, msg=f"Coeficiente distinto en {var}")

        vifs = self.resultado.df_vif.set_index("Variable")["VIF"].to_dict()
        self.assertAlmostEqual(vifs["categoria_producto_Plomería"], 3.2433, places=4)
        self.assertAlmostEqual(vifs["id_local_2"], 1.0380, places=4)

    def test_prediccion_celda_2_notebook(self):
        escenario = EscenarioDemanda(
            categoria_producto="Pinturas",
            id_local="1",
            precio_unitario=70000.0,
            stock_inicio_mes=250.0,
            margen_relativo=0.30,
            num_presentaciones=3,
            num_distribuidores=3,
        )
        pred = predecir_demanda(self.resultado, escenario)
        self.assertAlmostEqual(pred.pred_log, 1.3704, places=4)
        self.assertAlmostEqual(pred.pred_directa, 3.94, places=2)
        self.assertAlmostEqual(pred.pred_corregida, 4.05, places=2)
        self.assertAlmostEqual(pred.ic_inferior, 2.43, places=2)
        self.assertAlmostEqual(pred.ic_superior, 6.38, places=2)
        self.assertAlmostEqual(pred.ingreso_estimado, pred.pred_corregida * 70000.0, places=2)

    def test_prediccion_referencia_y_sede_2(self):
        esc_ref = EscenarioDemanda(
            categoria_producto="Construcción",
            id_local="2",
            precio_unitario=5000.0,
            stock_inicio_mes=300.0,
            margen_relativo=0.25,
            num_presentaciones=2,
            num_distribuidores=2,
        )
        pred = predecir_demanda(self.resultado, esc_ref)
        self.assertTrue(pred.ic_inferior < pred.pred_directa < pred.ic_superior)
        self.assertAlmostEqual(pred.pred_corregida, pred.pred_directa * self.resultado.factor_duan, places=6)

    def test_curva_sensibilidad_y_catalogo(self):
        esc = EscenarioDemanda("Pinturas", "1", 70000.0, 250.0, 0.30, 3, 3)
        curva = generar_curva_precio(self.resultado, esc, n_puntos=15)
        self.assertEqual(len(curva), 15)
        self.assertTrue((curva["demanda_esperada"].diff().dropna() < 0).all())

        catalogo = obtener_catalogo_productos(self.df_csv)
        self.assertEqual(len(catalogo), 32)
        self.assertTrue((catalogo["num_mes"] == 10).all())

        # Sin columnas descriptivas opcionales devuelve catálogo vacío sin fallar
        df_minimo = self.df_csv[list(COLUMNAS_MODELO)].copy()
        res_minimo = entrenar_modelo_demanda(df_minimo)
        self.assertEqual(res_minimo.n_obs, 320)
        self.assertTrue(obtener_catalogo_productos(df_minimo).empty)

    def test_interpretacion_y_resumen_texto(self):
        interp = interpretar_coeficientes(self.resultado)
        self.assertGreaterEqual(len(interp), 9)
        resumen = formatear_resumen_ols(self.resultado)
        self.assertIn("OLS Regression Results", resumen)
        self.assertIn("Factor de Duan", resumen)

    def test_validacion_errores(self):
        with self.assertRaises(ValueError):
            validar_dataset(self.df_csv.drop(columns=["x_margen_relativo"]))

        df_neg = self.df_csv.copy()
        df_neg.loc[0, "x_precio_unitario_base"] = 0.0
        with self.assertRaises(ValueError):
            validar_dataset(df_neg)

        with self.assertRaises(ValueError):
            validar_dataset(self.df_csv.head(5))


if __name__ == "__main__":
    unittest.main()
