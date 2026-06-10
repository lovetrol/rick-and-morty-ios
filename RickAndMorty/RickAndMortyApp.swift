//
//  RickAndMortyApp.swift
//  RickAndMorty
//
//  Created by Killua on 10/06/26.
//

import SwiftUI
import CoreData

@main
struct RickAndMortyApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
