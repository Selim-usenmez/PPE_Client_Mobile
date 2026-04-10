    //
    //  SupabaseConfig.swift
    //  NexusSport
    //
    //  Created by Usenmez Selim on 05/01/2026.
    //

import Foundation
import Supabase

// URL et Clé API (Anon)
let supabaseURL = URL(string: "https://csiklmhmkytihbudgdej.supabase.co")!
let supabaseKey = "sb_publishable_Uy4PVAeJuMusgTggoaIYOw_Ic7k83I6"

let supabase = SupabaseClient(supabaseURL: supabaseURL, supabaseKey: supabaseKey)
