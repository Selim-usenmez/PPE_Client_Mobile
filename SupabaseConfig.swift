    //
    //  SupabaseConfig.swift
    //  NexusSport
    //
    //  Created by Usenmez Selim on 05/01/2026.
    //

    import Foundation
    import Supabase

    // Ton URL récupérée sur ta capture d'écran API Settings
    let supabaseURL = URL(string: "https://csiklmhmkytihbudgdej.supabase.co")!

    // TA CLÉ ANON : Tu la trouveras juste en dessous du Project URL sur ta page Supabase
    let supabaseKey = "sb_publishable_Uy4PVAeJuMusgTggoaIYOw_Ic7k83I6"

    let supabase = SupabaseClient(supabaseURL: supabaseURL, supabaseKey: supabaseKey)
