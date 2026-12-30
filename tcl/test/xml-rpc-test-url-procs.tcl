ad_library {
    Verify that XML-RPC web tests use the automated testing endpoint.
}

aa_register_case -cats {api smoke production_safe} -bugs {2865 2867} xml_rpc_web_test_url {
    Check the destinations used by the XML-RPC and Lars Blogger web
    tests without sending HTTP requests or creating test objects.
} {
    set test_dir [file join [acs_package_root_dir xml-rpc] tcl test]
    set child [interp create -safe]
    try {
        interp eval $child {
            namespace eval acs::test {
                proc url {} {return $::test_url}
            }
            namespace eval xmlrpc {
                proc url {} {return /xml-rpc/}
            }
            proc ad_url {} {return https://production.example.invalid}
            proc ad_library args {}
            proc ad_proc args {}
            proc ad_generate_random_string {} {return example}
            proc aa_register_init_class args {}
            proc aa_register_case args {
                set ::test_body([lindex $args end-2]) [lindex $args end]
            }
            proc aa_run_with_teardown args {
                # Read the URL from the test, then stop before executing the
                # body that would send HTTP requests.
                return -code error -errorcode XML_RPC_TEST_URL [uplevel 1 {set url}]
            }
            proc destination {case_name} {
                try {
                    eval $::test_body($case_name)
                } trap XML_RPC_TEST_URL {url} {
                    return $url
                }
                error "Test $case_name did not reach its HTTP setup"
            }
        }

        interp invokehidden $child source [file join $test_dir xml-rpc-test-procs.tcl]
        set cases {xml_rpc_validate}

        set blogger_dir [file join [file dirname [acs_package_root_dir xml-rpc]] lars-blogger tcl test]
        if {[file isdirectory $blogger_dir]} {
            foreach filename {blogger-api-procs.tcl metaweblog-api-procs.tcl} {
                interp invokehidden $child source [file join $blogger_dir $filename]
            }
            lappend cases blogger_new_post blogger_edit_post blogger_list_user_blogs \
                blogger_get_user_info blogger_get_post blogger_get_recent_posts \
                blogger_delete_post mw_new_get_edit_post
        }

        foreach {test_url expected} {
            http://dev.example.invalid:8080 http://dev.example.invalid:8080/xml-rpc/
            https://test.example.invalid:8445/ https://test.example.invalid:8445/xml-rpc/
        } {
            interp eval $child [list set ::test_url $test_url]
            foreach case_name $cases {
                aa_equals "$case_name targets the test endpoint $test_url" \
                    [interp eval $child [list destination $case_name]] $expected
            }
        }
    } finally {
        interp delete $child
    }
}
