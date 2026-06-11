import XCTest

final class RickAndMortyUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCharactersListLoadsAndOpensDetail() throws {
        let app = XCUIApplication()
        app.launch()

        // La pantalla principal muestra el título "Personajes".
        XCTAssertTrue(
            app.navigationBars["Personajes"].waitForExistence(timeout: 15),
            "No apareció la pantalla de Personajes"
        )

        // Espera a que cargue al menos una celda desde la API y abre el detalle.
        let firstCell = app.cells.firstMatch
        XCTAssertTrue(firstCell.waitForExistence(timeout: 20), "No se cargó la lista de personajes")
        firstCell.tap()

        // El detalle muestra la sección de episodios.
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Episodios'")).firstMatch.waitForExistence(timeout: 20),
            "No se abrió el detalle del personaje"
        )
    }

    @MainActor
    func testTabsExist() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.tabBars.buttons["Personajes"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.tabBars.buttons["Favoritos"].exists)
        XCTAssertTrue(app.tabBars.buttons["Mapa"].exists)
    }
}
