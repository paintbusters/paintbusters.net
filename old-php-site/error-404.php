<?php 
/*****************************************/
/*** Set the HTTP response code to 404 ***/
/*****************************************/
http_response_code(404);
/*****************************************/
?>
<?php require './include/header.inc'; ?>

      <div class="container">
        <div class="row">
          <div class="col">
            <h1>Page Not Found</h1>
            <p>The requested page was not found.  We have recently redesigned the website and many
               of the pages have moved.</p>
          </div>
        </div>
      </div>

<?php require './include/footer.inc'; ?>
